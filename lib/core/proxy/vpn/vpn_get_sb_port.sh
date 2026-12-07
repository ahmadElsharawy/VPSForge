#!/bin/bash
# Print the public TCP port of a VPS's sing-box Reality server (empty if the VPN has none yet).
#   vpn_get_sb_port <vps>
vpn_get_sb_port() {
  local vps="${1:?vps}"
  incus config get "$vps" user.vpsforge.vpn_sb_port 2>/dev/null || true
}
