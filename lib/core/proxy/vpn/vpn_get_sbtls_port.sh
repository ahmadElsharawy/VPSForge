#!/bin/bash
# Print the public TCP port of a VPS's sing-box TLS+Vision server (for routers), or nothing when it is off.
#   vpn_get_sbtls_port <vps>
vpn_get_sbtls_port() {
  local vps="${1:?vps}"
  incus config get "$vps" user.vpsforge.vpn_sbtls_port 2>/dev/null || true
}
