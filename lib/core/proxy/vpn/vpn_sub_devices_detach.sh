#!/bin/bash
# Take the two subscription devices (vpnsub-pub, vpnsub-data) off a stopped VPS before it starts again. They point to
# things outside the VPS: a public port and a folder of this server. When the folder is gone (another server, or the VPN
# was removed since) or the port is held by another VPS, Incus refuses to start the VPS. vpn_sub_server_ensure adds them
# again (vpn_guest_apply, and every 5 minutes by cron).
#   vpn_sub_devices_detach <vps>
vpn_sub_devices_detach() {
  local vps="${1:?vps}" dev
  for dev in vpnsub-pub vpnsub-data; do
    incus config device remove "$vps" "$dev" >/dev/null 2>&1 || true
  done
  return 0
}
