#!/bin/bash
# Support tunnels for routers: ask for the VPS, the first port and how many routers, make them, and show the settings of each one.
tunnel_support_wizard() {
  local first count out port sshport
  clear
  echo "================================================================"
  echo "                 SUPPORT TUNNELS FOR ROUTERS"
  echo "================================================================"
  echo "Every router gets its own port, login and key. Give each router only"
  echo "its own settings: one router cannot use the port of another."
  echo
  run_wizard tunnel_wizard_step_vps || return
  read -r -p "First port [Enter=8080, 0=Back]: " first </dev/tty
  [ "$first" = "0" ] && return
  first="${first:-8080}"
  if ! [[ "$first" =~ ^[0-9]{4,5}$ ]] || [ "$first" -lt 1024 ] || [ "$first" -gt 65535 ]; then
    echo "ERROR: choose a port between 1024 and 65535."; pause; return
  fi
  read -r -p "How many routers [Enter=1, 0=Back]: " count </dev/tty
  [ "$count" = "0" ] && return
  count="${count:-1}"
  if ! [[ "$count" =~ ^[1-9][0-9]?$ ]]; then echo "ERROR: choose a number between 1 and 99."; pause; return; fi

  echo "Creating (ports already in use are skipped)..."
  out=$(tunnel_support_add "$TW_VPS" "$first" "$count") || echo "ERROR: not all of them could be created. The ones below work."
  sshport=$(get_vps_saved_port "$TW_VPS")
  for port in $(awk '$1 == "OK" { print $2 }' <<< "$out"); do
    echo
    echo "=== ROUTER ON PORT $port ==="
    tunnel_connect_show_settings "$TW_VPS" "${PUBLIC_IP:-SERVER-IP}" "${sshport:-22}" "$port" 22
  done
  echo
  echo "Open these TCP ports in your cloud firewall. Show the settings again any time: My tunnels > a tunnel > 5 > 4."
  pause
}
