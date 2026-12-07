#!/bin/bash
# Succeed only if the VPN behind $1 can NOT reach an internal address that the VPN VPS itself CAN reach
# directly. $1 is a local SOCKS5 port of the device VPS (1080 Reality, 1081 HY2, 1082 TLS, 1083 sing-box) or the
# name of a tunnel interface there (wgt, awgt: routes for the targets point into it). Targets: this server's
# bridge address, its main network address and its public address, another VPS, the device VPS, and (socks
# only) the VPN VPS's own local service (127.0.0.1) and its own address, and the cloud metadata service.
# A target the VPN VPS cannot reach even directly proves nothing and is skipped.
private_blocked() {
  local via="$1" target checked=0 targets
  targets="http://$XIP:18998/ http://$INCUS_GATEWAY:18997/ http://$HOSTIF:18996/ http://$PUBLIC_IP:18996/"
  case "$via" in
    ''|*[!0-9]*) ;;   # a tunnel: the targets above only
    *) targets="$targets http://$CIP:18998/ http://127.0.0.1:18996/ http://$SIP:18996/ http://169.254.169.254/" ;;
  esac
  for target in $targets; do
    incus exec "$S" -- curl -s -m 5 -o /dev/null "$target" </dev/null || { echo "skip $target (not reachable even directly)"; continue; }
    checked=$((checked + 1))
    case "$via" in
      ''|*[!0-9]*) in_c "curl -s -m 8 -o /dev/null --interface $via $target" ;;
      *) in_c "curl -s -m 8 -o /dev/null --socks5-hostname 127.0.0.1:$via $target" ;;
    esac && { echo "LEAK: $target reached through $via"; return 1; }
  done
  [ "$checked" -gt 0 ] || return 1   # at least one real internal target must have been tried
  # "blocked" proves nothing when the tunnel is simply down: the internet must work through it at the same time
  case "$via" in
    ''|*[!0-9]*) online_tun "$via" ;;
    *) online_via "$via" ;;
  esac || { echo "the internet does not work through $via, so 'blocked' proves nothing"; return 1; }
}
