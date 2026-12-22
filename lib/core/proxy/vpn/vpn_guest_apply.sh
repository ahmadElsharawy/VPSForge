#!/bin/bash
# Rebuild the Xray and Hysteria2 configs inside a VPS and restart them (after a device is added, removed or renewed).
#   vpn_guest_apply <vps>
vpn_guest_apply() {
  local vps="${1:?vps}"
  _vpn_guest_run_script "$vps" apply.sh || return 1
  # which versions of the configuration scripts are running now (vpn_guest_scripts_refresh applies newer ones)
  incus exec "$vps" --env D="$VPN_GUEST_DIR" -- sh -c 'cd "$D" && cat apply.sh wg_apply.sh awg_apply.sh sb_apply.sh 2>/dev/null | sha256sum > applied.sig' </dev/null || true
  vpn_sub_refresh "$vps" >/dev/null 2>&1 || true   # the permanent subscription links follow every change
  return 0
}
