#!/bin/bash
# Create-VPN wizard step 4 of 5: Tailscale in the same VPS, or not.
vpn_wizard_step_tailscale() {
  local last answer
  echo
  echo "Step 4 of 5 - Tailscale (optional)"
  echo "  The VPS also becomes an exit node of your own Tailscale network. You get a sign-in link at the end."
  last=$(pref_get vpn_ts n)
  read -r -p "Install Tailscale too? [y/n, Enter=$last, 0=Back]: " answer </dev/tty
  [ "$answer" = "0" ] && return "$WIZARD_BACK"
  answer="${answer:-$last}"
  if [[ "${answer,,}" =~ ^y ]]; then VW_TS=y; else VW_TS=n; fi
  pref_set vpn_ts "$VW_TS"
}
