#!/bin/bash
# Offline test: a clone, a restored backup and a restored snapshot of a VPS that has a VPN. A fake `incus` keeps each VPS as a
# folder (config, devices, files) and, like the real one, refuses to start a VPS whose proxy port another running VPS
# holds or whose disk source folder is missing.
vpn_copy_case() {
  local d
  d=$(mktemp -d)
  (
    VPN_SUB_DIR="$d/sub"; PENDING_DIR="$d"; PORT_FORWARD_RULES_FILE="$d/rules"; CADDY_CONF_DIR="$d/caddy"; PUBLIC_IP=1.2.3.4; INCUS_GATEWAY=10.0.0.1
    mkdir -p "$d/sub/51990" "$d/caddy"; : > "$d/rules"
    mkvps() { # name running
      mkdir -p "$d/v/$1/fs/etc/vpsforge-vpn" "$d/v/$1/fs/wants"; echo "$2" > "$d/v/$1/state"
      printf '%s\n' "user.vpsforge.vpn=51990" "user.vpsforge.vpn_wg_port=51820" "user.vpsforge.vpn_awg_port=443" "user.vpsforge.vpn_sb_port=41990" "user.vpsforge.vpn_sbtls_port=31990" "user.vpsforge.ip=10.0.0.5" > "$d/v/$1/config"
      printf '%s\n' "vpnsub-pub|51991" "vpnsub-data|$d/sub/51990" "vpsforge-tun|x" > "$d/v/$1/devices"
      touch "$d/v/$1/fs/wants/vpsforge-"{vpn,hy2,wg,awg,singbox,vpnsub-51990}.service
    }
    incus() {
      local n="$2" p o dev f
      case "$1 $2" in
        "config get") grep "^$4=" "$d/v/$3/config" 2>/dev/null | cut -d= -f2-; return 0 ;;
        "config unset") sed -i "/^$4=/d" "$d/v/$3/config"; return 0 ;;
        "config set") sed -i "/^${4%%=*}=/d" "$d/v/$3/config"; case "$4" in *=*) echo "$4" ;; *) echo "$4=$5" ;; esac >> "$d/v/$3/config"; return 0 ;;
        "config device")
          case "$3" in
            remove) grep -q "^$5|" "$d/v/$4/devices" || return 1; sed -i "/^$5|/d" "$d/v/$4/devices" ;;
            get) grep -q "^$5|" "$d/v/$4/devices" || return 1 ;;
          esac
          return 0 ;;
        "file delete") rm "$d/v/${3%%/*}/fs/wants/$(basename "$3")" 2>/dev/null; return ;;
        "snapshot restore") return 0 ;;
      esac
      case "$1" in
        copy) cp -r "$d/v/$2" "$d/v/$3"; echo STOPPED > "$d/v/$3/state" ;;
        import) cp -r "$2" "$d/v/$3"; echo STOPPED > "$d/v/$3/state" ;;
        stop) echo STOPPED > "$d/v/$2/state" ;;
        start)
          while IFS='|' read -r dev f; do
            case "$dev" in
              vpnsub-data) [ -d "$f" ] || { echo "Missing source path $f"; return 1; } ;;
              vpnsub-pub) for o in "$d/v"/*; do
                  [ "$o" != "$d/v/$n" ] && [ "$(cat "$o/state")" = RUNNING ] && grep -qx "vpnsub-pub|$f" "$o/devices" && { echo "listen tcp 0.0.0.0:$f: address already in use"; return 1; }
                done ;;
            esac
          done < "$d/v/$n/devices"
          echo RUNNING > "$d/v/$n/state" ;;
        exec)
          [ "$(cat "$d/v/$n/state")" = RUNNING ] || return 1
          case "$*" in
            *'[ -d "$D" ]'*) [ -d "$d/v/$n/fs/etc/vpsforge-vpn" ] ;;
            *'rm -rf "$D"'* | *"rm -rf /etc/vpsforge-vpn"*) rm -rf "$d/v/$n/fs/etc/vpsforge-vpn"; case "$*" in *vpsforge-singbox*) echo "$n" >> "$d/vpn_cleaned" ;; esac ;;
          esac ;;
        list) python3 -c '
import json, os, sys
r = sys.argv[1] + "/v"; out = []
for n in sorted(os.listdir(r)):
    out.append({"name": n, "config": dict(l.rstrip("\n").split("=", 1) for l in open(r + "/" + n + "/config"))})
print(json.dumps(out))' "$d" ;;
        info) [ -d "$d/v/$2" ] ;;
      esac
    }
    get_state() { cat "$d/v/$1/state" 2>/dev/null; }
    is_vps_running() { [ "$(get_state "$1")" = RUNNING ]; }
    get_ip() { incus config get "$1" user.vpsforge.ip; }
    for p in check_fixed_port_available pending_operation_set pending_operation_clear mark_vps_state configure_vps_network_device wait_guest_eth0 \
      apply_guest_static_network configure_guest_dns set_guest_hostname set_vps_saved_port add_forward_rule save_iptables iptables get_vps_user get_vps_password \
      set_vps_user set_vps_password apply_incus_compatibility_profile _import_restore_proxy tunnel_reconcile_import get_vps_saved_port restore_vps_port_forwards_metadata; do
      eval "$p() { return 0; }"
    done
    vpn_guest_apply() { echo "$1" >> "$d/applied"; }
    vpn_sub_refresh() { echo "$1" >> "$d/refreshed"; }
    _import_unpack_archive() { incus import "$1" "$2"; }
    left() { grep -c 'vpsforge.vpn' "$d/v/$1/config"; }

    mkvps src RUNNING
    _clone_vps_steps src new 2 10.0.0.6 9002 > "$d/out" 2>&1; echo "rc=$?" > "$d/r_clone"
    { get_state new; left new; ls "$d/v/new/fs/wants" | wc -l; [ -d "$d/v/new/fs/etc/vpsforge-vpn" ] && echo files || echo clean; grep -cx new "$d/vpn_cleaned"; } 2>/dev/null | tr -d ' ' | tr '\n' ' ' >> "$d/r_clone"
    { left src; ls "$d/v/src/fs/wants" | wc -l; grep -c vpnsub "$d/v/src/devices"; ls "$d/sub"; } | tr -d ' ' | tr '\n' ' ' > "$d/r_src"

    rules_to_apply=(); hold_name=""; new_ip=10.0.0.7; new_num=3; new_port=9003; ROOT_PASSWORD=x
    cp -r "$d/v/src" "$d/bk"
    file_path="$d/bk"; target_name=copy
    _import_vps_backup_apply > "$d/out2" 2>&1
    { get_state copy; left copy; [ -d "$d/v/copy/fs/etc/vpsforge-vpn" ] && echo files || echo clean; grep -c 'restored without it' "$d/out2"; } | tr '\n' ' ' > "$d/r_beside"
    # the server the backup came from is gone (or the VPN was removed here): its folder does not exist
    rm -rf "$d/v/src" "$d/v/new" "$d/v/copy" "$d/sub/51990"; : > "$d/applied"
    target_name=src
    _import_vps_backup_apply > "$d/out3" 2>&1
    { get_state src; left src; grep -cx src "$d/applied"; } | tr '\n' ' ' > "$d/r_newhost"
    # replacing the VPS it came from: the old one is put aside under another name with the same VPN port
    rm -rf "$d/v/src"; mkvps src-hold STOPPED; hold_name=src-hold; : > "$d/applied"
    _import_vps_backup_apply > "$d/out4" 2>&1
    { left src; grep -cx src "$d/applied"; } | tr '\n' ' ' > "$d/r_replace"
    # a snapshot from before the VPN was removed
    rm -rf "$d/v"; mkvps snap RUNNING
    restore_vps_snapshot snap s1 > "$d/out5" 2>&1
    { get_state snap; grep -cx snap "$d/refreshed" 2>/dev/null || echo 0; } | tr '\n' ' ' > "$d/r_snap"
  )
  t "vpn copy: a clone starts beside its source, with no VPN ports, boot links or files of it" "rc=0 RUNNING 0 0 clean 1" "$(tr '\n' ' ' < "$d/r_clone" | sed 's/ *$//')"
  t "vpn copy: the source keeps its VPN, devices and subscription folder" "5 6 2 51990" "$(sed 's/ *$//' "$d/r_src")"
  t "vpn copy: a backup restored beside its original starts without the original's VPN, and says so" "RUNNING 0 clean 1" "$(sed 's/ *$//' "$d/r_beside")"
  t "vpn copy: a backup restored where the subscription folder is missing starts, and its VPN is applied" "RUNNING 5 1" "$(sed 's/ *$//' "$d/r_newhost")"
  t "vpn copy: a backup that replaces its original keeps the VPN" "5 1" "$(sed 's/ *$//' "$d/r_replace")"
  t "vpn copy: a snapshot from before the VPN was removed starts" "RUNNING 1" "$(sed 's/ *$//' "$d/r_snap")"
  rm -rf "$d"
}
