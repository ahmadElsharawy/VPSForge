#!/bin/bash
# Check the VPN VPS firewall for WireGuard and AmneziaWG: tunnel users may not forward to any private range
# nor to this server's public address, the gateway or the VPS's own addresses (blocked_ips.txt), and may not reach the VPS itself.
t_fw_rules() {
  incus exec "$S" --env D="$VPN_GUEST_DIR" -- sh -c '
    for i in wg0 awg0; do
      iptables -C INPUT -i $i -j DROP || exit 1
      for net in 10.0.0.0/8 172.16.0.0/12 192.168.0.0/16 100.64.0.0/10 169.254.0.0/16 127.0.0.0/8; do
        iptables -C FORWARD -i $i -d $net -j REJECT || exit 1
      done
      while read -r ip; do iptables -C FORWARD -i $i -d "$ip" -j REJECT || exit 1; done < "$D/blocked_ips.txt"
    done
    [ -s "$D/blocked_ips.txt" ]
  ' </dev/null
}
