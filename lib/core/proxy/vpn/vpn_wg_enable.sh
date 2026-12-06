#!/bin/bash
# Give a VPS's VPN WireGuard: reserve its public UDP port (under the same lock as the Hysteria2 port),
# open the forward to the VPS, and rewrite the VPN files so WireGuard starts. Safe to repeat: a VPS
# that already has a WireGuard port keeps it.
#   vpn_wg_enable <vps> <public_port>
vpn_wg_enable() {
  local vps="${1:?vps}" ext="${2:?public port}" ip wg_ext
  ip=$(get_ip "$vps")
  [ -n "$ip" ] || { echo "ERROR: $vps has no IP address."; return 1; }
  wg_ext=$(vpn_get_wg_port "$vps")
  if [ -z "$wg_ext" ]; then
    exec 202>"${PENDING_DIR:-/tmp}/.vpn-hyport.lock" 2>/dev/null || true
    flock 202 2>/dev/null || true
    wg_ext=$(_vpn_pick_wg_port "$ext")
    if ! incus config set "$vps" user.vpsforge.vpn_wg_port "$wg_ext"; then
      flock -u 202 2>/dev/null || true
      return 1
    fi
    if ! port_forward_apply_rule udp 0.0.0.0 "$wg_ext" "$ip" "$VPN_WG_INNER_PORT"; then
      flock -u 202 2>/dev/null || true
      echo "ERROR: iptables refused the WireGuard UDP rule."
      return 1
    fi
    port_forward_append_rule_to_file "$PORT_FORWARD_RULES_FILE" udp 0.0.0.0 "$wg_ext" "$ip" "$VPN_WG_INNER_PORT"
    flock -u 202 2>/dev/null || true
    save_iptables
  fi
  vpn_server_setup "$vps" || return 1
}
