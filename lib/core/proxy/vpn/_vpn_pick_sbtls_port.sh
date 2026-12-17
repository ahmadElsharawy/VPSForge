#!/bin/bash
# Pick the public TCP port for a new sing-box TLS+Vision server: VPN port - 20000 when that is 1024 or more
# (46000 -> 26000, 51990 -> 31990), else the first port of VPN_SBTLS_PORTS; a port must be free on the host,
# in the rules file and in live iptables DNAT rules, and must not be one of the VPN's own ports.
# Prints nothing when no port is free.
#   _vpn_pick_sbtls_port <vpn_public_port>
_vpn_pick_sbtls_port() {
  local ext="${1:?port}" p first
  first=$((ext - VPN_SBTLS_PORT_OFFSET))
  [ "$first" -ge 1024 ] || first=""
  for p in $first $VPN_SBTLS_PORTS; do
    [ "$p" != "$ext" ] && [ "$p" != "$((ext + 1))" ] && [ "$p" != "$((ext + VPN_TLS_PORT_OFFSET))" ] || continue
    [ -z "$(host_port_owner "$p" tcp)" ] || continue
    awk -F'|' -v p="$p" '$1 == "tcp" && $3 == p { f = 1 } END { exit !f }' "$PORT_FORWARD_RULES_FILE" 2>/dev/null && continue
    iptables -t nat -S PREROUTING 2>/dev/null | grep -qE -- "-p tcp -m tcp --dport ${p} -j DNAT" && continue
    echo "$p"
    return 0
  done
  return 0
}
