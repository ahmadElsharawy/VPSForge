#!/bin/bash
# Print the WireGuard script that lives inside the VPS (/etc/vpsforge-vpn/wg_apply.sh).
# It makes one interface (wg0) with one peer per enabled device of devices.txt, NAT for the tunnel,
# and a rule that keeps tunnel traffic off private networks (like the Hysteria2 rules).
# Keys and tunnel IPs are kept in wg_peers.txt (name|private|public|ip): a device keeps its key and IP
# when others come and go. Runs from apply.sh, and at boot through the vpsforge-wg service.
# Needs WG_PORT (from apply.env). Plain sh and the wg/ip/iptables tools only (no wg-quick, no bash).
vpn_guest_wg_script() {
  cat <<'EOF_WG'
#!/bin/sh
D=/etc/vpsforge-vpn
cd "$D" || exit 1
umask 077
[ -f apply.env ] && . ./apply.env
[ -n "${WG_PORT:-}" ] || exit 0
command -v wg >/dev/null 2>&1 || { echo "WARNING: wireguard-tools is missing." >&2; exit 1; }
touch devices.txt wg_peers.txt
[ -s wg.key ] || wg genkey > wg.key
[ -s wg.pub ] || wg pubkey < wg.key > wg.pub
# 1) one line per device: keep its old key and IP, make a new key for a new device
: > wg_peers.new
while IFS='|' read -r name id mode f4 f5 limit expires state; do
  [ -n "$name" ] || continue
  line=$(awk -F'|' -v n="$name" '$1 == n { print; exit }' wg_peers.txt)
  if [ -z "$line" ]; then
    priv=$(wg genkey)
    pub=$(printf '%s\n' "$priv" | wg pubkey)
    line="$name|$priv|$pub|"
  fi
  echo "$line" >> wg_peers.new
done < devices.txt
# 2) give a tunnel IP to every new line (10.66.66.1 is the server); devices removed from devices.txt drop out
awk -F'|' 'BEGIN { OFS = "|"; used["10.66.66.1"] = 1 }
  { n++; l[n] = $0; if ($4 != "") used[$4] = 1 }
  END {
    for (i = 1; i <= n; i++) {
      split(l[i], f, "|")
      if (f[4] == "") {
        for (k = 2; k <= 254; k++) {
          ip = "10.66.66." k
          if (!(ip in used)) { used[ip] = 1; f[4] = ip; break }
        }
      }
      print f[1], f[2], f[3], f[4]
    }
  }' wg_peers.new > wg_peers.tmp
mv -f wg_peers.tmp wg_peers.txt
rm -f wg_peers.new
# 3) the interface config: only enabled devices are peers (a switched-off device is left out, like Xray)
{
  echo "[Interface]"
  echo "PrivateKey = $(cat wg.key)"
  echo "ListenPort = $WG_PORT"
  while IFS='|' read -r name id mode f4 f5 limit expires state; do
    [ -n "$name" ] || continue
    [ -z "$state" ] || [ "$state" = "on" ] || continue
    line=$(awk -F'|' -v n="$name" '$1 == n { print; exit }' wg_peers.txt)
    pub=$(printf '%s\n' "$line" | cut -d'|' -f3)
    ip=$(printf '%s\n' "$line" | cut -d'|' -f4)
    [ -n "$pub" ] && [ -n "$ip" ] || continue
    echo ""
    echo "[Peer]"
    echo "# $name"
    echo "PublicKey = $pub"
    echo "AllowedIPs = $ip/32"
  done < devices.txt
} > wg0.setconf.new
ip link show wg0 >/dev/null 2>&1 || ip link add wg0 type wireguard || { echo "WARNING: WireGuard is not available in this VPS." >&2; exit 1; }
ip addr replace 10.66.66.1/24 dev wg0
wg syncconf wg0 wg0.setconf.new || { echo "WARNING: WireGuard refused its config." >&2; exit 1; }
mv -f wg0.setconf.new wg0.setconf
ip link set wg0 mtu 1340   # the same MTU as the client configs
# the port can be busy for a moment: try again; if it never comes up say so (a silent DOWN interface serves nobody) and fail at the end
up_rc=1
for _try in 1 2 3 4 5 6 7 8 9 10; do ip link set wg0 up 2>/dev/null && { up_rc=0; break; }; sleep 1; done
[ "$up_rc" = 0 ] || echo "WARNING: wg0 could not come up (is UDP ${WG_PORT} used by another program?)." >&2
# no fq queue on the tunnel and no UDP GRO forwarding on the network card: measured on 2026-12-24 (Marseille, off and on in
# turns), no gain, AmneziaWG uploads slower. A VPS where an unreleased version set them goes back.
if command -v tc >/dev/null 2>&1 && tc qdisc show dev wg0 2>/dev/null | grep -q '^qdisc fq '; then tc qdisc del dev wg0 root >/dev/null 2>&1 || true; fi
# 4) forwarding and NAT for the tunnel; private networks are refused (the same list as the Hysteria2 ACL)
sysctl -q -w net.ipv4.ip_forward=1 >/dev/null 2>&1 || true
out=$(ip -4 route show default | awk '{ print $5; exit }')
[ -n "$out" ] || { echo "WARNING: no default route for WireGuard NAT." >&2; exit 1; }
if command -v ethtool >/dev/null 2>&1 && ethtool -k "$out" 2>/dev/null | grep -q '^rx-udp-gro-forwarding: on'; then
  ethtool -K "$out" rx-udp-gro-forwarding off >/dev/null 2>&1 || true
fi
iptables -t nat -C POSTROUTING -s 10.66.66.0/24 -o "$out" -j MASQUERADE 2>/dev/null \
  || iptables -t nat -A POSTROUTING -s 10.66.66.0/24 -o "$out" -j MASQUERADE
for net in 0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.168.0.0/16; do
  iptables -C FORWARD -i wg0 -d "$net" -j REJECT 2>/dev/null || iptables -I FORWARD -i wg0 -d "$net" -j REJECT
done
# this server's public address, the gateway and this VPS's own addresses (blocked_ips.txt, made by apply.sh)
[ -f blocked_ips.txt ] || : > blocked_ips.txt
while read -r bip; do
  [ -n "$bip" ] || continue
  iptables -C FORWARD -i wg0 -d "$bip" -j REJECT 2>/dev/null || iptables -I FORWARD -i wg0 -d "$bip" -j REJECT
done < blocked_ips.txt
iptables -C FORWARD -i wg0 -j ACCEPT 2>/dev/null || iptables -A FORWARD -i wg0 -j ACCEPT
iptables -C FORWARD -o wg0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT 2>/dev/null \
  || iptables -A FORWARD -o wg0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
# tunnel devices may not reach this VPS itself (its services, its private addresses)
iptables -C INPUT -i wg0 -j DROP 2>/dev/null || iptables -I INPUT -i wg0 -j DROP
# 5) start again after a reboot (systemd; the other init systems start it when apply.sh runs)
if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
  if [ ! -f /etc/systemd/system/vpsforge-wg.service ]; then
    {
      echo "[Unit]"
      echo "Description=VPSForge VPN (WireGuard)"
      echo "After=network-online.target"
      echo "[Service]"
      echo "Type=oneshot"
      echo "RemainAfterExit=yes"
      echo "ExecStart=/bin/sh $D/wg_apply.sh"
      echo "[Install]"
      echo "WantedBy=multi-user.target"
    } > /etc/systemd/system/vpsforge-wg.service
    systemctl daemon-reload
    systemctl enable vpsforge-wg >/dev/null 2>&1
  fi
  # umask 077 above makes the unit 0600, and systemd warns "world-inaccessible" at every boot: units are public config
  chmod 644 /etc/systemd/system/vpsforge-wg.service 2>/dev/null || true
fi
exit "$up_rc"
EOF_WG
}
