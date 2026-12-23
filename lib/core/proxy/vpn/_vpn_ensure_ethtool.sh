#!/bin/bash
# Put ethtool inside a VPN VPS that does not have it yet (new ones get it with the other packages). A failure
# only means the VPS goes without UDP GRO forwarding; it is tried again at the next update.
#   _vpn_ensure_ethtool <vps>
_vpn_ensure_ethtool() {
  local vps="${1:?vps}"
  incus exec "$vps" -- sh -c '
    command -v ethtool >/dev/null 2>&1 && exit 0
    if command -v apt-get >/dev/null 2>&1; then
      DEBIAN_FRONTEND=noninteractive apt-get -o Acquire::ForceIPv4=true install -y --no-install-recommends ethtool
    elif command -v apk >/dev/null 2>&1; then
      apk add --no-cache ethtool
    elif command -v dnf >/dev/null 2>&1; then
      dnf install -y ethtool
    fi
  ' </dev/null >/dev/null 2>&1 || echo "  VPN scripts: ethtool could not be installed inside $vps."
}
