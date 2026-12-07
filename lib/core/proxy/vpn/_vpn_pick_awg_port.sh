#!/bin/bash
# Pick the public UDP port for a new AmneziaWG: the first port of VPN_AWG_PORTS that nothing on this
# server uses (same checks as the WireGuard/Hysteria2 pickers), else <fallback>.
#   _vpn_pick_awg_port <fallback_port>
_vpn_pick_awg_port() {
  local fallback="${1:?port}" p
  for p in $VPN_AWG_PORTS; do
    [ -z "$(host_port_owner "$p" udp)" ] || continue
    awk -F'|' -v p="$p" '$1 == "udp" && $3 == p { f = 1 } END { exit !f }' "$PORT_FORWARD_RULES_FILE" 2>/dev/null && continue
    iptables -t nat -S PREROUTING 2>/dev/null | grep -qE -- "-p udp -m udp --dport ${p} -j DNAT" && continue
    echo "$p"
    return 0
  done
  echo "$fallback"
}
