#!/bin/bash
# Start the small web servers the private-access test aims at: one in the device VPS, one in the third
# test VPS, one inside the VPN VPS (its own local service), and two on this server (its bridge address and
# every address, so also its own network address). private_targets_down stops them.
private_targets_up() {
  in_c 'nohup python3 -m http.server 18998 --bind 0.0.0.0 >/dev/null 2>&1 & sleep 1'
  incus exec "$X" -- sh -c 'nohup python3 -m http.server 18998 --bind 0.0.0.0 >/dev/null 2>&1 & sleep 1' </dev/null
  incus exec "$S" -- sh -c 'nohup python3 -m http.server 18996 --bind 0.0.0.0 >/dev/null 2>&1 & sleep 1' </dev/null
  ( cd /tmp && setsid python3 -m http.server 18997 --bind "$INCUS_GATEWAY" >/dev/null 2>&1 & )
  ( cd /tmp && setsid python3 -m http.server 18996 --bind 0.0.0.0 >/dev/null 2>&1 & )
  iptables -I INPUT 1 -s "$SIP" -d "$INCUS_GATEWAY" -p tcp --dport 18997 -j ACCEPT
  iptables -I INPUT 1 -s "$SIP" -p tcp --dport 18996 -j ACCEPT
  sleep 1
}
