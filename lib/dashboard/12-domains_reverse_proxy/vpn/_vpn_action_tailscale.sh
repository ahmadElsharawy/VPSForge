#!/bin/bash
# Interactive action: Tailscale on a VPN's VPS (an exit node of the owner's own Tailscale network), or its removal.
_vpn_action_tailscale() {
  local st answer
  if vpn_pick_vpn; then
    st=$(vpn_ts_status "$VPN_VPS")
    if [ "${st%%|*}" = on ]; then
      echo "Tailscale is on in $VPN_VPS (${st#*|})."
      read -r -p "Remove it? [y/N]: " answer </dev/tty
      if [[ "${answer,,}" =~ ^y ]]; then vpn_ts_remove "$VPN_VPS" && echo "Tailscale removed from $VPN_VPS."; fi
    else
      vpn_ts_setup_show "$VPN_VPS" || true
    fi
  fi
  pause
}
