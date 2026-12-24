#!/bin/bash
# After vpn_copy_forget, once the copy runs: take the original's VPN out of it (device list, keys, programs, services,
# firewall rules). Does nothing on a copy that has none.
#   vpn_copy_clean_guest <vps>
vpn_copy_clean_guest() {
  local vps="${1:?vps}"
  [ -z "$(vpn_get_port "$vps")" ] || return 0   # it has a VPN of its own
  incus exec "$vps" --env D="$VPN_GUEST_DIR" -- sh -c '[ -d "$D" ]' </dev/null >/dev/null 2>&1 || return 0
  vpn_remove "$vps"
}
