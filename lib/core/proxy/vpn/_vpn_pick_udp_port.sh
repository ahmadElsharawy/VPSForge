#!/bin/bash
# Pick a public UDP port: the first of <ports> that nothing on this server uses (no listener,
# no port-forward rule, no DNAT rule), else <fallback>.
#   _vpn_pick_udp_port <fallback_port> <ports...>
_vpn_pick_udp_port() {
  local fallback="${1:?port}" p
  shift
  for p in "$@"; do
    [ -z "$(host_port_owner "$p" udp)" ] || continue
    awk -F'|' -v p="$p" '$1 == "udp" && $3 == p { f = 1 } END { exit !f }' "$PORT_FORWARD_RULES_FILE" 2>/dev/null && continue
    iptables -t nat -S PREROUTING 2>/dev/null | grep -qE -- "-p udp -m udp --dport ${p} -j DNAT" && continue
    echo "$p"
    return 0
  done
  echo "$fallback"
}
