#!/bin/bash
# Print the public UDP port of a VPS's WireGuard (empty if the VPN has no WireGuard yet).
#   vpn_get_wg_port <vps>
vpn_get_wg_port() {
  local vps="${1:?vps}"
  incus config get "$vps" user.vpsforge.vpn_wg_port 2>/dev/null || true
}
