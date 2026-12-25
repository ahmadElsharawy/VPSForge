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
      echo "Installing Tailscale in $VPN_VPS (an exit node)..."
      if vpn_ts_enable "$VPN_VPS"; then
        st=$(vpn_ts_status "$VPN_VPS" 20)
        case "$st" in
          login\|*) echo "Open this link and sign in to your Tailscale account:"
            echo "  ${st#*|}"
            echo "Then, at https://login.tailscale.com/admin/machines: allow its exit node, and disable its key expiry." ;;
          on\|*) echo "Tailscale is on (${st#*|})." ;;
          *) echo "ERROR: no sign-in link yet. Try again in a minute." ;;
        esac
      else
        echo "ERROR: Tailscale was not set up."
      fi
    fi
  fi
  pause
}
