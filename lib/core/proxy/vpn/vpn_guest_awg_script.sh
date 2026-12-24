#!/bin/bash
# Print the AmneziaWG script that lives inside the VPS (/etc/vpsforge-vpn/awg_apply.sh).
# It runs awg0 in the kernel when the host has the AmneziaWG module (_ensure_host_awg_kmod), else the
# userspace amneziawg-go, with one peer per enabled device of devices.txt,
# generates obfuscation params once in awg_params.env, and configures NAT and firewall rules.
#   vpn_guest_awg_script
vpn_guest_awg_script() {
  cat <<'EOF_AWG'
#!/bin/sh
PATH="/usr/local/bin:$PATH"
D=/etc/vpsforge-vpn
cd "$D" || exit 1
umask 077
[ -f apply.env ] && . ./apply.env
[ -n "${AWG_PORT:-}" ] || exit 0
command -v awg >/dev/null 2>&1 || { echo "WARNING: amneziawg-tools (awg) is missing." >&2; exit 1; }
touch devices.txt awg_peers.txt
[ -s awg.key ] || awg genkey > awg.key
[ -s awg.pub ] || awg pubkey < awg.key > awg.pub
# 0) obfuscation parameters generated once per VPN and shared by server and every client
if [ ! -s awg_params.env ]; then
  s1=$(od -An -tu2 -N2 /dev/urandom | awk '{ print ($1 % 136) + 15 }')
  s2=$(od -An -tu2 -N2 /dev/urandom | awk '{ print ($1 % 136) + 15 }')
  while [ "$((s1 + 56))" -eq "$s2" ]; do
    s2=$(od -An -tu2 -N2 /dev/urandom | awk '{ print ($1 % 136) + 15 }')
  done
  h1=""; h2=""; h3=""; h4=""
  for var in h1 h2 h3 h4; do
    while :; do
      v=$(od -An -tu4 -N4 /dev/urandom | awk '{ print ($1 % 2147483643) + 5 }')
      case " $h1 $h2 $h3 $h4 " in *" $v "*) continue;; esac
      eval "$var=\$v"
      break
    done
  done
  {
    echo "JC=4"
    echo "JMIN=40"
    echo "JMAX=70"
    echo "S1=$s1"
    echo "S2=$s2"
    echo "H1=$h1"
    echo "H2=$h2"
    echo "H3=$h3"
    echo "H4=$h4"
  } > awg_params.env.new
  mv -f awg_params.env.new awg_params.env
fi
. ./awg_params.env
# 1) one line per device: keep its old key and IP, make a new key for a new device
: > awg_peers.new
while IFS='|' read -r name id mode f4 f5 limit expires state; do
  [ -n "$name" ] || continue
  line=$(awk -F'|' -v n="$name" '$1 == n { print; exit }' awg_peers.txt)
  if [ -z "$line" ]; then
    priv=$(awg genkey)
    pub=$(printf '%s\n' "$priv" | awg pubkey)
    line="$name|$priv|$pub|"
  fi
  echo "$line" >> awg_peers.new
done < devices.txt
# 2) give a tunnel IP to every new line (10.77.77.1 is the server); devices removed from devices.txt drop out
awk -F'|' 'BEGIN { OFS = "|"; used["10.77.77.1"] = 1 }
  { n++; l[n] = $0; if ($4 != "") used[$4] = 1 }
  END {
    for (i = 1; i <= n; i++) {
      split(l[i], f, "|")
      if (f[4] == "") {
        for (k = 2; k <= 254; k++) {
          ip = "10.77.77." k
          if (!(ip in used)) { used[ip] = 1; f[4] = ip; break }
        }
      }
      print f[1], f[2], f[3], f[4]
    }
  }' awg_peers.new > awg_peers.tmp
mv -f awg_peers.tmp awg_peers.txt
rm -f awg_peers.new
# 3) the interface config: only enabled devices are peers (a switched-off device is left out, like WireGuard)
{
  echo "[Interface]"
  echo "PrivateKey = $(cat awg.key)"
  echo "ListenPort = $AWG_PORT"
  echo "Jc = $JC"
  echo "Jmin = $JMIN"
  echo "Jmax = $JMAX"
  echo "S1 = $S1"
  echo "S2 = $S2"
  echo "H1 = $H1"
  echo "H2 = $H2"
  echo "H3 = $H3"
  echo "H4 = $H4"
  while IFS='|' read -r name id mode f4 f5 limit expires state; do
    [ -n "$name" ] || continue
    [ -z "$state" ] || [ "$state" = "on" ] || continue
    line=$(awk -F'|' -v n="$name" '$1 == n { print; exit }' awg_peers.txt)
    pub=$(printf '%s\n' "$line" | cut -d'|' -f3)
    ip=$(printf '%s\n' "$line" | cut -d'|' -f4)
    [ -n "$pub" ] && [ -n "$ip" ] || continue
    echo ""
    echo "[Peer]"
    echo "# $name"
    echo "PublicKey = $pub"
    echo "AllowedIPs = $ip/32"
  done < devices.txt
} > awg0.setconf.new
# 3) awg0: in the kernel when the host has the module (a test link tells), else amneziawg-go. A userspace
#    awg0 moves to the kernel once the module is there; keys and peers stay in awg0.setconf.
if ip -d link show awg0 2>/dev/null | grep -qw amneziawg; then
  :
elif ip link add awgtest0 type amneziawg >/dev/null 2>&1; then
  ip link del awgtest0 >/dev/null 2>&1 || true
  pkill -x amneziawg-go >/dev/null 2>&1 || true
  # pkill only sends the signal. Wait until the old daemon has let go of the UDP port: while it still holds it the kernel awg0
  # cannot open its socket, 'ip link set up' fails and awg0 stays DOWN for ever (seen on a real VPS: "Could not create IPv4 socket").
  w=0; while pgrep -x amneziawg-go >/dev/null 2>&1 && [ "$w" -lt 50 ]; do sleep 0.2; w=$((w + 1)); done
  pkill -9 -x amneziawg-go >/dev/null 2>&1 && sleep 1
  ip link del awg0 >/dev/null 2>&1 || true
  rm -f /var/run/amneziawg/awg0.sock
  ip link add awg0 type amneziawg || { echo "WARNING: AmneziaWG failed to create awg0 in the kernel." >&2; exit 1; }
elif ! ip link show awg0 >/dev/null 2>&1 || [ ! -S /var/run/amneziawg/awg0.sock ]; then
  command -v amneziawg-go >/dev/null 2>&1 || { echo "WARNING: amneziawg-go is missing." >&2; exit 1; }
  ip link del awg0 >/dev/null 2>&1 || true
  /usr/local/bin/amneziawg-go awg0 || { echo "WARNING: AmneziaWG failed to create awg0 (missing /dev/net/tun?)." >&2; exit 1; }
fi
ip addr replace 10.77.77.1/24 dev awg0
awg syncconf awg0 awg0.setconf.new || { echo "WARNING: AmneziaWG refused its config." >&2; exit 1; }
mv -f awg0.setconf.new awg0.setconf
ip link set awg0 mtu 1340   # the same MTU as the client configs
# the port can be busy for a moment: try again; if it never comes up say so (a silent DOWN interface serves nobody) and fail at the end
up_rc=1
for _try in 1 2 3 4 5 6 7 8 9 10; do ip link set awg0 up 2>/dev/null && { up_rc=0; break; }; sleep 1; done
[ "$up_rc" = 0 ] || echo "WARNING: awg0 could not come up (is UDP ${AWG_PORT} used by another program?)." >&2
# no fq queue on the tunnel and no UDP GRO forwarding on the network card: measured on 2026-12-24 (Marseille, off and on in
# turns), no gain, AmneziaWG uploads slower. A VPS where an unreleased version set them goes back.
if command -v tc >/dev/null 2>&1 && tc qdisc show dev awg0 2>/dev/null | grep -q '^qdisc fq '; then tc qdisc del dev awg0 root >/dev/null 2>&1 || true; fi
# 4) forwarding and NAT for the tunnel; private networks are refused (same list as WireGuard/Hysteria2)
sysctl -q -w net.ipv4.ip_forward=1 >/dev/null 2>&1 || true
out=$(ip -4 route show default | awk '{ print $5; exit }')
[ -n "$out" ] || { echo "WARNING: no default route for AmneziaWG NAT." >&2; exit 1; }
if command -v ethtool >/dev/null 2>&1 && ethtool -k "$out" 2>/dev/null | grep -q '^rx-udp-gro-forwarding: on'; then
  ethtool -K "$out" rx-udp-gro-forwarding off >/dev/null 2>&1 || true
fi
iptables -t nat -C POSTROUTING -s 10.77.77.0/24 -o "$out" -j MASQUERADE 2>/dev/null \
  || iptables -t nat -A POSTROUTING -s 10.77.77.0/24 -o "$out" -j MASQUERADE
for net in 0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.168.0.0/16; do
  iptables -C FORWARD -i awg0 -d "$net" -j REJECT 2>/dev/null || iptables -I FORWARD -i awg0 -d "$net" -j REJECT
done
# this server's public address, the gateway and this VPS's own addresses (blocked_ips.txt, made by apply.sh)
[ -f blocked_ips.txt ] || : > blocked_ips.txt
while read -r bip; do
  [ -n "$bip" ] || continue
  iptables -C FORWARD -i awg0 -d "$bip" -j REJECT 2>/dev/null || iptables -I FORWARD -i awg0 -d "$bip" -j REJECT
done < blocked_ips.txt
iptables -C FORWARD -i awg0 -j ACCEPT 2>/dev/null || iptables -A FORWARD -i awg0 -j ACCEPT
iptables -C FORWARD -o awg0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT 2>/dev/null \
  || iptables -A FORWARD -o awg0 -m conntrack --ctstate RELATED,ESTABLISHED -j ACCEPT
# tunnel devices may not reach this VPS itself (its services, its private addresses)
iptables -C INPUT -i awg0 -j DROP 2>/dev/null || iptables -I INPUT -i awg0 -j DROP
# 5) start again after a reboot: awg_apply.sh makes awg0 itself (kernel or amneziawg-go). The unit is
#    rewritten when it differs (older ones started amneziawg-go first, which kept awg0 out of the kernel).
if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
  {
    echo "[Unit]"
    echo "Description=VPSForge VPN (AmneziaWG)"
    echo "After=network-online.target"
    echo "[Service]"
    echo "Type=oneshot"
    echo "RemainAfterExit=yes"
    echo "ExecStart=/bin/sh $D/awg_apply.sh"
    echo "[Install]"
    echo "WantedBy=multi-user.target"
  } > /tmp/vpsforge-awg.service.new
  if ! cmp -s /tmp/vpsforge-awg.service.new /etc/systemd/system/vpsforge-awg.service; then
    mv -f /tmp/vpsforge-awg.service.new /etc/systemd/system/vpsforge-awg.service
    systemctl daemon-reload
    systemctl enable vpsforge-awg >/dev/null 2>&1
  else
    rm -f /tmp/vpsforge-awg.service.new
  fi
  # umask 077 above makes the unit 0600, and systemd warns "world-inaccessible" at every boot: units are public config
  chmod 644 /etc/systemd/system/vpsforge-awg.service 2>/dev/null || true
fi
exit "$up_rc"
EOF_AWG
}
