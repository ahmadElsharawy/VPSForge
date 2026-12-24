#!/bin/bash
# Make support tunnels for several routers: one port, one login and one key per router, so a router can never use
# another router's port or key. Ports that are taken (a tunnel, a service in the VPS, a public port) are skipped.
# Prints one line per router: "OK <port>" or "FAIL <port>". Fails if fewer than asked were made.
#   tunnel_support_add <vps> <first_port> <how_many>
tunnel_support_add() {
  local vps="${1:?vps}" port="${2:?first port}" want="${3:?how many}" made=0 tries=0 busy
  busy=" $(list_vps_listening_ports "$vps" 2>/dev/null | tr '\n' ' ') $(get_vps_saved_port "$vps") "
  while [ "$made" -lt "$want" ] && [ "$tries" -lt $((want + 50)) ] && [ "$port" -le 65535 ]; do
    tries=$((tries + 1))
    if [[ "$busy" == *" $port "* ]] || tunnel_get_records "$vps" | awk -F'|' -v p="$port" '$1 == p { f = 1 } END { exit !f }' ||
       awk -F'|' -v p="$port" '$3 == p { f = 1 } END { exit !f }' "$PORT_FORWARD_RULES_FILE" 2>/dev/null ||
       ! port_forward_host_conflict "$port" tcp >/dev/null 2>&1; then
      port=$((port + 1)); continue
    fi
    tunnel_access_remove "$vps" "$port"   # leftovers of an older tunnel on this port must not come back
    # 22 = the SSH port of the router, the only thing a support tunnel carries
    if ! tunnel_create "$vps" "$port" 22 "$port" "" >/dev/null; then echo "FAIL $port"; return 1; fi
    echo "OK $port"
    made=$((made + 1)); port=$((port + 1))
  done
  [ "$made" -eq "$want" ]
}
