#!/bin/bash
# Offline test: the 5-minute check leaves the subscription server of a VPN alone while all of it is in place (it used to take its
# folder and public port away and restart it every time), and repairs it when something is missing or new.
sub_steady_case() {
  local d
  d=$(mktemp -d); mkdir -p "$d/g" "$d/dev" "$d/lib/core/proxy/vpn"; echo v1 > "$d/lib/core/proxy/vpn/vpn_sub_server.py"
  (
    VPN_SUB_DIR="$d/sub"; LIB_DIR="$d/lib"
    vpn_get_port() { echo 51990; }; vpn_guest_uid() { id -u; }; save_iptables() { :; }; pgrep() { return 1; }; ss() { :; }
    iptables() { case "$1" in -C) [ -f "$d/fw" ] ;; -I) : > "$d/fw" ;; esac; }
    systemctl() { return 1; }
    incus() {   # devices are files in dev/, the guest's disk is g/, its service runs while g/run exists
      case "$1 $2 $3" in
        "config device get") cat "$d/dev/$5.$6" ;;
        "config device remove") echo "remove $5" >> "$d/log"; rm "$d/dev/$5".* ;;
        "config device add") echo "add $5" >> "$d/log"; shift 6; local dev kv; dev=vpnsub-pub; case "$*" in *source=*) dev=vpnsub-data ;; esac
          for kv in "$@"; do echo "${kv#*=}" > "$d/dev/$dev.${kv%%=*}"; done ;;
        "file push"*) cp "$4" "$d/g/${5##*/}" ;;
        exec*) shift 3
          if [ "$1" = sh ]; then
            case "$3" in *"systemctl restart"*) echo restart >> "$d/log"; : > "$d/g/run"; return ;; "cat > /etc/systemd"*) cat > "$d/g/unit"; return ;; esac
            ( systemctl() { [ -f "$d/g/run" ]; }; mkdir -p "$d/g/data/subs"; eval "$(printf '%s' "$3" | sed "s#/etc/vpsforge-vpn/sub#$d/g#g")" )
          elif [ "$1" = systemctl ]; then [ -f "$d/g/run" ]; fi ;;
      esac
    }
    step() { : > "$d/log"; vpn_sub_server_ensure v1 < /dev/null; echo "$1 $? $(wc -l < "$d/log")" >> "$d/r"; }
    step first; step same; step same
    rm -f "$d/fw"; step firewall; [ -f "$d/fw" ] && echo open >> "$d/r"
    rm -f "$d/g/run"; step stopped; step same
    rm -f "$d"/dev/vpnsub-pub.*; step port; step same
    echo v2 > "$d/lib/core/proxy/vpn/vpn_sub_server.py"; step update; step same
    mkdir -p "$d/sub/.tls"; echo c > "$d/sub/.tls/cert.pem"; echo k > "$d/sub/.tls/key.pem"; step cert; step same
    echo c2 > "$d/sub/.tls/cert.pem"; step renewed; cat "$d/g/cert.pem" >> "$d/r"; step same
  ) > /dev/null 2>&1
  t "subscriptions: nothing is touched while all is in place, and what is missing or new is put back" \
    "first 0 5|same 0 0|same 0 0|firewall 0 0|open|stopped 0 5|same 0 0|port 0 5|same 0 0|update 0 5|same 0 0|cert 0 5|same 0 0|renewed 0 5|c2|same 0 0|" \
    "$(tr '\n' '|' < "$d/r")"
  rm -rf "$d"
}
