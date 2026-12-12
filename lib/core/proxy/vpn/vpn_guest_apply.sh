#!/bin/bash
# Rebuild the Xray and Hysteria2 configs inside a VPS and restart them (after a device is added, removed or renewed).
#   vpn_guest_apply <vps>
vpn_guest_apply() {
  local vps="${1:?vps}"
  _vpn_guest_run_script "$vps" apply.sh || return 1
  vpn_sub_refresh "$vps" >/dev/null 2>&1 || true   # the permanent subscription links follow every change
  return 0
}
