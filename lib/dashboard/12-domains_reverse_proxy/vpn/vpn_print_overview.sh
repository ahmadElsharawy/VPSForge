#!/bin/bash
# Print every VPN and its devices: connected or last seen, data used / limit, days left.
vpn_print_overview() {
  local row vps port line dev_name dev_ip dev_mac ago used limit expires state seen data days any=0 now
  now=$(date +%s)
  while IFS= read -r row; do
    [ -n "$row" ] || continue
    any=1
    vps="${row%%|*}"; port="${row#*|}"
    local wg_port awg_port sb_port sbtls_port wg_txt="" awg_txt="" sb_txt="" sbtls_txt=""
    wg_port=$(vpn_get_wg_port "$vps")
    awg_port=$(vpn_get_awg_port "$vps")
    sb_port=$(vpn_get_sb_port "$vps")
    sbtls_port=$(vpn_get_sbtls_port "$vps")
    [ -n "$wg_port" ] && wg_txt=", WireGuard UDP $wg_port"
    [ -n "$awg_port" ] && awg_txt=", AmneziaWG UDP $awg_port"
    [ -n "$sb_port" ] && sb_txt=", sing-box Reality (routers) TCP $sb_port"
    [ -n "$sbtls_port" ] && sbtls_txt=", sing-box TLS+Vision (routers) TCP $sbtls_port"
    echo "VPN on $vps   ->  ${PUBLIC_IP:-SERVER}  Reality TCP $port, Hysteria2 UDP $(vpn_get_hy_port "$vps"), TLS TCP $((port + VPN_TLS_PORT_OFFSET))$wg_txt$awg_txt$sb_txt$sbtls_txt"
    while IFS= read -r line; do
      [ -n "$line" ] || continue
      IFS='|' read -r dev_name dev_ip dev_mac ago used limit expires state <<< "$line"
      if [ -z "$ago" ]; then seen="never connected"
      elif [ "$ago" -lt 180 ]; then seen="CONNECTED"
      elif [ "$ago" -lt 3600 ]; then seen="seen $((ago / 60)) min ago"
      else seen="seen $((ago / 3600)) h ago"; fi
      data=$(awk -v b="${used:-0}" 'BEGIN { printf "%.1f", b / 1073741824 }')
      if [ "${limit:-0}" -gt 0 ]; then data="$data/${limit} GB"; else data="$data GB/unlimited"; fi
      if [ "${expires:-0}" -gt 0 ]; then
        if [ "$expires" -gt "$now" ]; then days="$(( (expires - now + 86399) / 86400 )) days left"; else days="time is over"; fi
      else
        days="no end date"
      fi
      case "$state" in
        off-data) seen="OFF: data limit reached";;
        off-time) seen="OFF: days are over";;
      esac
      printf '    %-18s %-20s %-15s %s\n' "$dev_name" "$data" "$days" "$seen"
    done < <(vpn_list_devices "$vps")
  done < <(vpn_all_vps)
  [ "$any" -eq 1 ] || echo "No VPN yet."
}
