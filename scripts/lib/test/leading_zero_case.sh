#!/bin/bash
# Offline test: numbers typed with a leading 0. "08" used to stop the 5-minute check (bash reads it as octal), so the VPNs
# after that one had no limits and no fresh links; "010" days became 8.
leading_zero_case() {
  local d now
  d=$(mktemp -d); now=$(date +%s)
  (
    VPN_SUB_DIR="$d/sub"; PUBLIC_IP=1.2.3.4; VPN_GUEST_DIR=/x; mkdir -p "$d/sub"
    is_vps_running() { return 0; }
    vpn_get_port() { case "$1" in v1) echo 51990 ;; v2) echo 52990 ;; *) cat "$d/port" 2>/dev/null ;; esac; }
    vpn_guest_uid() { id -u; }
    logger() { :; }
    _vpn_guest_keys() { printf 'PUB\nSID\n'; }
    for f in vpn_get_sni vpn_get_hy_port vpn_get_sb_port vpn_get_sbtls_port; do eval "$f() { echo 1; }"; done
    vpn_sub_server_ensure() { echo "$1" >> "$d/served"; }
    vpn_guest_check() { echo "$1" >> "$d/checked"; }
    vpn_all_vps() { printf 'v1|51990\nv2|52990\n'; }
    vpn_list_devices() { [ "$1" = v1 ] && echo "old|id0|full||0|08|0|on"; echo "phone|id1|full||0|5|0|on"; }
    vpn_check_limits
    echo "$(tr '\n' ' ' < "$d/checked")| $(tr '\n' ' ' < "$d/served")| $(cat "$d"/sub/51990/subs/* | grep -c "total=8589934592;")" > "$d/r_check"
    # what a new device or a renewal saves
    vpn_guest_apply() { return 0; }
    incus() { local a; for a in "$@"; do case "$a" in LIMIT=*|EXPIRES=*) echo "$a" ;; esac; done >> "$d/saved"; }
    : > "$d/saved"; vpn_add_device v1 a 08 010 > "$d/out" 2>&1
    vpn_set_device_limits v1 a 09 08 >> "$d/out" 2>&1
    awk -F= -v now="$now" '/LIMIT/ { printf "%s ", $2 } /EXPIRES/ { printf "%dd ", ($2 - now + 43200) / 86400 }' "$d/saved" > "$d/r_dev"
    # the VPN port and the Hysteria2 port
    run_guarded() { shift; echo "$3"; }
    vpn_create v3 08443 > "$d/r_port" 2>&1
    echo 8443 > "$d/port"
    get_ip() { echo 10.0.0.5; }; host_port_owner() { :; }; save_iptables() { :; }; vpn_sub_refresh() { :; }; sync_vps_metadata() { :; }
    PORT_FORWARD_RULES_FILE="$d/rules"; : > "$d/rules"; port_forward_apply_rule() { echo "$3" > "$d/hy"; }; port_forward_delete_rule() { :; }
    vpn_set_hy_port v3 0443 > /dev/null 2>&1; cat "$d/hy" >> "$d/r_port"
  ) > /dev/null 2>&1
  t "leading 0: a device saved with 08 GB does not stop the check of the VPNs after it" "v1 v2 | v1 v2 | 1" "$(cat "$d/r_check" 2>/dev/null)"
  t "leading 0: 08 GB and 010 days are 8 and 10, on a new device and a renewal" "8 10d 9 8d " "$(cat "$d/r_dev" 2>/dev/null)"
  t "leading 0: ports 08443 and 0443 are 8443 and 443" "8443 443" "$(tr '\n' ' ' < "$d/r_port" 2>/dev/null | sed 's/ $//')"
  rm -rf "$d"
}
