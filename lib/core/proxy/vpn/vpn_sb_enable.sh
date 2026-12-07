#!/bin/bash
# Give a VPS's VPN the sing-box Reality server (for routers): install sing-box, reserve its public TCP
# port (same lock as the other ports), open the forward, and rewrite the VPN files so it starts.
#   vpn_sb_enable <vps> <public_port>
vpn_sb_enable() {
  local vps="${1:?vps}" ext="${2:?public port}" ip sb_ext
  ip=$(get_ip "$vps")
  [ -n "$ip" ] || { echo "ERROR: $vps has no IP address."; return 1; }
  _vpn_install_sb "$vps" || return 1
  sb_ext=$(vpn_get_sb_port "$vps")
  if [ -z "$sb_ext" ]; then
    exec 204>"${PENDING_DIR:-/tmp}/.vpn-hyport.lock" 2>/dev/null || true
    flock 204 2>/dev/null || true
    sb_ext=$(_vpn_pick_sb_port "$ext")
    if [ -z "$sb_ext" ]; then
      flock -u 204 2>/dev/null || true
      echo "ERROR: no free TCP port for sing-box on this server."
      return 1
    fi
    if ! incus config set "$vps" user.vpsforge.vpn_sb_port "$sb_ext"; then
      flock -u 204 2>/dev/null || true
      return 1
    fi
    if ! port_forward_apply_rule tcp 0.0.0.0 "$sb_ext" "$ip" "$VPN_SB_INNER_PORT"; then
      flock -u 204 2>/dev/null || true
      echo "ERROR: iptables refused the sing-box TCP rule."
      return 1
    fi
    port_forward_append_rule_to_file "$PORT_FORWARD_RULES_FILE" tcp 0.0.0.0 "$sb_ext" "$ip" "$VPN_SB_INNER_PORT"
    flock -u 204 2>/dev/null || true
    save_iptables
  fi
  vpn_server_setup "$vps" || return 1
}
