#!/bin/bash
# Show one device's AmneziaWG config (.conf, paste it into the AmneziaWG app) and its QR code.
#   vpn_show_awg <vps> <device_name>
vpn_show_awg() {
  local vps="${1:?vps}" name="${2:?name}" conf
  [ -n "$(vpn_get_awg_port "$vps")" ] || { echo "ERROR: this VPN has no AmneziaWG yet (Edit a VPN > AmneziaWG)."; return 1; }
  conf=$(vpn_device_awg_conf "$vps" "$name") || { echo "ERROR: device '$name' not found or AmneziaWG is not ready."; return 1; }
  echo "----- AmneziaWG config of '$name' (save it as a .conf file) -----"
  printf '%s\n' "$conf"
  echo "----- QR code (AmneziaWG app: + > Scan QR code) -----"
  printf '%s' "$conf" | incus exec "$vps" -- qrencode -t ansiutf8 2>/dev/null || echo "(QR code not available: qrencode is missing in the VPS)"
}
