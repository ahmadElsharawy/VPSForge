#!/bin/bash
# After an update, give every running VPS that has tunnels the current ssh rules and watchdog: a tunnel made before
# keeps its old ones otherwise. Runs from the host setup. Open tunnels stay connected.
#   tunnel_guest_refresh
tunnel_guest_refresh() {
  local vps
  tunnel_all_records | cut -d'|' -f1 | sort -u | while read -r vps; do
    [ -n "$vps" ] && is_vps_running "$vps" </dev/null || continue
    enable_vps_tunnel_access "$vps" </dev/null >/dev/null || echo "  Tunnels: could not update the settings inside $vps; it is tried again next time."
  done
  return 0
}
