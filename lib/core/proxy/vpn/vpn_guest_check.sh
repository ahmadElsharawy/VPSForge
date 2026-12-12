#!/bin/bash
# Run the limits checker inside one VPS: adds up usage and, unless "collect" is given,
# switches off devices that passed their data limit or their days.
# It gets the same settings as vpn_guest_apply, because check.sh runs apply.sh when it switches a device off.
#   vpn_guest_check <vps> [collect]
vpn_guest_check() {
  local vps="${1:?vps}"
  _vpn_guest_run_script "$vps" check.sh "${2:-}"
}
