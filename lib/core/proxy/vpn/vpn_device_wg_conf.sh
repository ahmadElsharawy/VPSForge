#!/bin/bash
# Print the WireGuard client config (.conf) of one device of a VPN. Import it in any WireGuard app,
# or show it as a QR code. Its private key and tunnel IP are read from the VPS (wg_peers.txt).
#   vpn_device_wg_conf <vps> <device>
vpn_device_wg_conf() {
  local vps="${1:?vps}" name="${2:?name}" wg_ext out srv_pub priv pub ip
  wg_ext=$(vpn_get_wg_port "$vps")
  [ -n "$wg_ext" ] || return 1
  out=$(incus exec "$vps" --env D="$VPN_GUEST_DIR" --env N="$name" -- sh -c '
    cd "$D" || exit 1
    cat wg.pub
    awk -F"|" -v n="$N" "\$1 == n { print \$2 \"|\" \$3 \"|\" \$4; exit }" wg_peers.txt
  ' </dev/null 2>/dev/null) || return 1
  srv_pub=$(sed -n 1p <<< "$out")
  IFS='|' read -r priv pub ip <<< "$(sed -n 2p <<< "$out")"
  [ -n "$srv_pub" ] && [ -n "$priv" ] && [ -n "$ip" ] || return 1
  [ -n "${PUBLIC_IP:-}" ] || get_public_ip >/dev/null 2>&1
  # MTU 1340 measured best on WAN path 1480 + container eth0 1420 (safe for nested NAT; lower to 1280 if needed).
  printf '[Interface]\nPrivateKey = %s\nAddress = %s/32\nDNS = 8.8.8.8, 1.1.1.1\nMTU = 1340\n\n[Peer]\nPublicKey = %s\nEndpoint = %s:%s\nAllowedIPs = 0.0.0.0/0\nPersistentKeepalive = 25\n' \
    "$priv" "$ip" "$srv_pub" "$PUBLIC_IP" "$wg_ext"
}
