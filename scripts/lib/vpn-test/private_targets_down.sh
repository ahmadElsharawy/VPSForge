#!/bin/bash
# Stop the web servers started by private_targets_up and close their firewall openings.
private_targets_down() {
  local p
  in_c 'pkill -f "[h]ttp.server 18998"' >/dev/null 2>&1
  incus exec "$X" -- sh -c 'pkill -f "[h]ttp.server 18998"' </dev/null >/dev/null 2>&1
  incus exec "$S" -- sh -c 'pkill -f "[h]ttp.server 18996"' </dev/null >/dev/null 2>&1
  for p in $(pgrep -f "[h]ttp.server 1899[67]"); do kill "$p" 2>/dev/null; done
  iptables -D INPUT -s "$SIP" -d "$INCUS_GATEWAY" -p tcp --dport 18997 -j ACCEPT 2>/dev/null
  iptables -D INPUT -s "$SIP" -p tcp --dport 18996 -j ACCEPT 2>/dev/null
  return 0
}
