#!/bin/bash
# Print the state of a VPS's Tailscale: "on|<its Tailscale address>", "login|<sign-in link>", "off|" (there, not
# running) or nothing (never enabled). Waits up to [seconds] for the link.
#   vpn_ts_status <vps> [seconds]
vpn_ts_status() {
  local vps="${1:?vps}"
  [ "$(incus config get "$vps" user.vpsforge.vpn_ts 2>/dev/null)" = 1 ] || return 0
  incus exec "$vps" --env W="${2:-0}" -- sh -c '
    i=0
    while :; do
      j=$(tailscale status --json 2>/dev/null)
      s=$(printf "%s\n" "$j" | sed -n "s/^ *\"BackendState\": \"\(.*\)\",*\$/\1/p")
      l=$(printf "%s\n" "$j" | sed -n "s/^ *\"AuthURL\": \"\(.*\)\",*\$/\1/p")
      if [ "$s" = Running ]; then echo "on|$(tailscale ip -4 2>/dev/null)"; exit 0; fi
      if [ -n "$l" ]; then echo "login|$l"; exit 0; fi
      [ "$i" -lt "$W" ] || break
      i=$((i + 1)); sleep 1
    done
    echo "off|"
  ' </dev/null 2>/dev/null
}
