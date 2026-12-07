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
  echo "3) Links: Add link (sing-box 1.14.8 or newer; -ROUTER links are the fast ones on a router)"
  links=$(vpn_device_sub "$vps" "$name") || links=""
  printf '%s\n' "$links" | grep -- '-ROUTER$'
  printf '%s\n' "$links" | grep -v -- '-ROUTER$'
  echo
  if vpn_sub_refresh "$vps" && url=$(vpn_sub_url "$vps" "$name"); then
    echo "4) Subscription link (all links, updates by itself):"
    echo "   $url"
  fi
  echo
  echo "The router tries them in this order: AmneziaWG, WireGuard, then the links."
}
