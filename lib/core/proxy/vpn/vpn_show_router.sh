#!/bin/bash
# Print everything a router needs for one device, in the order the router bot asks for it:
# AmneziaWG .conf, WireGuard .conf, then the links (the -ROUTER ones first) and the subscription link.
#   vpn_show_router <vps> <device>
vpn_show_router() {
  local vps="${1:?vps}" name="${2:?name}" conf links url
  echo "===== Router setup for '$name' (keep it private) ====="
  echo
  echo "1) AmneziaWG (fastest on a router): VPN menu > AmneziaWG > Add > paste everything between the lines"
  echo "------------------------------------------------------------"
  if conf=$(vpn_device_awg_conf "$vps" "$name"); then printf '%s\n' "$conf"; else echo "(AmneziaWG is not ready on this VPN)"; fi
  echo "------------------------------------------------------------"
  echo
  echo "2) WireGuard: VPN menu > WireGuard > Add > paste everything between the lines"
  echo "------------------------------------------------------------"
  if conf=$(vpn_device_wg_conf "$vps" "$name"); then printf '%s\n' "$conf"; else echo "(WireGuard is not ready on this VPN)"; fi
  echo "------------------------------------------------------------"
  echo
  # Only the router links and Hysteria2: the other links are slower on a router, and a router that keeps both under one
  # name could connect through the slow one.
  echo "3) Links: Add link, paste all these lines in one message (sing-box 1.14.8 or newer)"
  links=$(vpn_device_sub "$vps" "$name") || links=""
  printf '%s\n' "$links" | grep -- '-ROUTER$'
  printf '%s\n' "$links" | grep -- '-HY2$'
  echo
  if vpn_sub_refresh "$vps" && url=$(vpn_sub_url "$vps" "$name"); then
    case "$url" in
      https://*) echo "4) Or the subscription link (updates by itself):"; echo "   $url" ;;
      *) echo "4) The subscription link is http (this server has no TLS certificate): routers refuse it; paste the links above." ;;
    esac
  fi
  echo
  echo "The router tries them in this order: AmneziaWG, WireGuard, then the links."
}
