#!/bin/bash
# Give a VPS's VPN AmneziaWG: ensure /dev/net/tun and binaries exist, reserve its public UDP port
# (under the same lock as WireGuard/Hysteria2), open the forward, and rewrite VPN files so AmneziaWG starts.
#   vpn_awg_enable <vps> <public_port>
vpn_awg_enable() {
  local vps="${1:?vps}" ext="${2:?public port}" ip awg_ext
  ip=$(get_ip "$vps")
  [ -n "$ip" ] || { echo "ERROR: $vps has no IP address."; return 1; }
  [ -e /dev/net/tun ] || modprobe tun >/dev/null 2>&1 || true
  if [ -e /dev/net/tun ] && ! incus config device get "$vps" vpsforge-tun type >/dev/null 2>&1; then
    incus config device add "$vps" vpsforge-tun unix-char source=/dev/net/tun path=/dev/net/tun >/dev/null 2>&1 || true
  fi
  if ! incus exec "$vps" -- sh -c '[ -x /usr/local/bin/amneziawg-go ] && [ -x /usr/local/bin/awg ]' </dev/null >/dev/null 2>&1; then
    _vpn_install_awg "$vps" || return 1
  fi
  awg_ext=$(vpn_get_awg_port "$vps")
  if [ -z "$awg_ext" ]; then
    exec 203>"${PENDING_DIR:-/tmp}/.vpn-hyport.lock" 2>/dev/null || true
    flock 203 2>/dev/null || true
    awg_ext=$(_vpn_pick_awg_port "$ext")
    if ! incus config set "$vps" user.vpsforge.vpn_awg_port "$awg_ext"; then
      flock -u 203 2>/dev/null || true
      return 1
    fi
    if ! port_forward_apply_rule udp 0.0.0.0 "$awg_ext" "$ip" "$VPN_AWG_INNER_PORT"; then
      flock -u 203 2>/dev/null || true
      echo "ERROR: iptables refused the AmneziaWG UDP rule."
      return 1
    fi
    port_forward_append_rule_to_file "$PORT_FORWARD_RULES_FILE" udp 0.0.0.0 "$awg_ext" "$ip" "$VPN_AWG_INNER_PORT"
    flock -u 203 2>/dev/null || true
    save_iptables
  fi
  lsmod 2>/dev/null | grep -q '^amneziawg ' || _ensure_host_awg_kmod   # awg0 in the kernel when it builds
  vpn_server_setup "$vps" || return 1
}
