#!/bin/bash
# Install Tailscale in a VPN's VPS and show the owner's sign-in link. The VPN itself is not touched, whatever happens here.
#   vpn_ts_setup_show <vps>
vpn_ts_setup_show() {
  local vps="${1:?vps}" st
  echo "Installing Tailscale in $vps (an exit node)..."
  vpn_ts_enable "$vps" || { echo "ERROR: Tailscale was not set up. The VPN works without it; try again from VPN menu 8."; return 1; }
  st=$(vpn_ts_status "$vps" 20)
  case "$st" in
    login\|*) echo "Open this link and sign in to your Tailscale account:"
      echo "  ${st#*|}"
      echo "Then, at https://login.tailscale.com/admin/machines: allow its exit node, and disable its key expiry." ;;
    on\|*) echo "Tailscale is on (${st#*|})." ;;
    *) echo "ERROR: no sign-in link yet. Try again in a minute from VPN menu 8."; return 1 ;;
  esac
}
