#!/bin/bash
# Print the AmneziaWG client config (.conf) of one device of a VPN (for the AmneziaWG app).
#   vpn_device_awg_conf <vps> <device>
vpn_device_awg_conf() {
  local vps="${1:?vps}" name="${2:?name}" awg_ext out srv_pub priv pub ip jc jmin jmax s1 s2 h1 h2 h3 h4
  awg_ext=$(vpn_get_awg_port "$vps")
  [ -n "$awg_ext" ] || return 1
  out=$(incus exec "$vps" --env D="$VPN_GUEST_DIR" --env N="$name" -- sh -c '
    cd "$D" || exit 1
    cat awg.pub
    awk -F"|" -v n="$N" "\$1 == n { print \$2 \"|\" \$3 \"|\" \$4; exit }" awg_peers.txt
    [ -s awg_params.env ] && . ./awg_params.env && printf "%s|%s|%s|%s|%s|%s|%s|%s|%s\n" "$JC" "$JMIN" "$JMAX" "$S1" "$S2" "$H1" "$H2" "$H3" "$H4"
  ' </dev/null 2>/dev/null) || return 1
  srv_pub=$(sed -n 1p <<< "$out")
  IFS='|' read -r priv pub ip <<< "$(sed -n 2p <<< "$out")"
  IFS='|' read -r jc jmin jmax s1 s2 h1 h2 h3 h4 <<< "$(sed -n 3p <<< "$out")"
  [ -n "$srv_pub" ] && [ -n "$priv" ] && [ -n "$ip" ] && [ -n "$jc" ] && [ -n "$h4" ] || return 1
  [ -n "${PUBLIC_IP:-}" ] || get_public_ip >/dev/null 2>&1
  # MTU 1340 measured best on WAN path 1480 + container eth0 1420 (safe for nested NAT; lower to 1280 if needed).
  printf '[Interface]\nPrivateKey = %s\nAddress = %s/32\nDNS = 8.8.8.8, 1.1.1.1\nMTU = 1340\nJc = %s\nJmin = %s\nJmax = %s\nS1 = %s\nS2 = %s\nH1 = %s\nH2 = %s\nH3 = %s\nH4 = %s\nI1 = %s\n\n[Peer]\nPublicKey = %s\nEndpoint = %s:%s\nAllowedIPs = 0.0.0.0/0\nPersistentKeepalive = 25\n' \
    "$priv" "$ip" "$jc" "$jmin" "$jmax" "$s1" "$s2" "$h1" "$h2" "$h3" "$h4" "$VPN_AWG_I1" "$srv_pub" "$PUBLIC_IP" "$awg_ext"
}
