#!/bin/bash
# Print the read-only sh script that reports one machine (the server, or a VPS through incus exec):
# VPN processes and units, TCP settings, wg0/awg0, listening ports and firewall / NAT rules.
rc_probe() {
  cat <<'EOF_PROBE'
for p in xray hysteria sing-box amneziawg-go dnsmasq sshd caddy dockerd irqbalance; do
  pgrep -x "$p" >/dev/null 2>&1 && echo "process $p running"
done
if command -v systemctl >/dev/null 2>&1; then
  systemctl list-units --all --plain --no-legend 'vpsforge*' 2>/dev/null | awk '{ print "unit " $1 " " $3 }'
  systemctl --failed --plain --no-legend 2>/dev/null | awk 'NF { print "unit-failed " $1 }'
fi
for k in net.ipv4.tcp_congestion_control net.ipv4.tcp_rmem net.ipv4.tcp_wmem net.ipv4.ip_forward; do
  v=$(sysctl -n "$k" 2>/dev/null) && echo "sysctl $k=$v"
done
for i in wg0 awg0; do
  ip link show "$i" >/dev/null 2>&1 || continue
  if ip -o link show "$i" 2>/dev/null | grep -q '[<,]UP[,>]'; then echo "link $i up"; else echo "link $i DOWN"; fi
  command -v tc >/dev/null 2>&1 && tc qdisc show dev "$i" 2>/dev/null | sed "s/^/queue $i /"
  if [ "$i" = wg0 ]; then tool=wg; else tool=awg; fi
  command -v "$tool" >/dev/null 2>&1 && echo "peers $i $("$tool" show "$i" peers 2>/dev/null | wc -l)"
done
out=$(ip -4 route show default 2>/dev/null | awk '{ print $5; exit }')
if [ -n "$out" ] && command -v ethtool >/dev/null 2>&1; then
  ethtool -k "$out" 2>/dev/null | grep -E 'generic-receive-offload|rx-udp-gro-forwarding' | sed 's/^/offload /'
fi
# listening ports without process ids; UDP from 32768 up is left out (short-lived lookup sockets)
ss -H -lntu 2>/dev/null | awk '{ n = split($5, a, ":"); if ($1 == "udp" && a[n] + 0 >= 32768) next; print "listen " $1 " " $5 }'
# rules only (-S shows no counters and changes none). The sing-box blocks (VPSF_SBB / VPSF_SBI) are left out:
# they exist only while an old sing-box still runs, and a reboot rightly drops them.
for ipt in iptables ip6tables; do
  command -v "$ipt" >/dev/null 2>&1 || continue
  for table in filter nat mangle; do
    "$ipt" -t "$table" -S 2>/dev/null | grep -v '^-A VPSF_SB[BI] ' | sed "s/^/rule $ipt $table /"
  done
done
exit 0
EOF_PROBE
}
