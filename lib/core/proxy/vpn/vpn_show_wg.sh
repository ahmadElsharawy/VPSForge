#!/bin/bash
# Show one device's WireGuard config (.conf, paste it into the WireGuard app or the router) and its QR code.
# The config holds the device's private key: show it only to that device's owner.
#   vpn_show_wg <vps> <device_name>
vpn_show_wg() {
  local vps="${1:?vps}" name="${2:?name}" conf
  [ -n "$(vpn_get_wg_port "$vps")" ] || { echo "ERROR: this VPN has no WireGuard yet (Edit a VPN > WireGuard)."; return 1; }
  conf=$(vpn_device_wg_conf "$vps" "$name") || { echo "ERROR: device '$name' not found or WireGuard is not ready."; return 1; }
  echo "----- WireGuard config of '$name' (save it as a .conf file) -----"
  printf '%s\n' "$conf"
  echo "----- QR code (WireGuard app: + > Create from QR code) -----"
  printf '%s' "$conf" | incus exec "$vps" -- qrencode -t ansiutf8 2>/dev/null || echo "(QR code not available: qrencode is missing in the VPS)"
}
