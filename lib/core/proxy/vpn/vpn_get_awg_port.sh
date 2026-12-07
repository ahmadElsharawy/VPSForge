#!/bin/bash
# Print the public UDP port of a VPS's AmneziaWG (empty if the VPN has no AmneziaWG yet).
#   vpn_get_awg_port <vps>
vpn_get_awg_port() {
  local vps="${1:?vps}"
  incus config get "$vps" user.vpsforge.vpn_awg_port 2>/dev/null || true
}
