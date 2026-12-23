#!/bin/bash
# Offline test of scripts/reboot-check.sh with a fake server and VPS: same state compares equal whatever the
# counters and handle numbers are, real losses are reported, and nothing that changes a machine is ever called.
reboot_check_case() {
  local d out rc
  d=$(mktemp -d)
  mkdir -p "$d/bin" "$d/etc/modules-load.d" "$d/etc/sysctl.d" "$d/sys/module/tcp_bbr" "$d/sys/class/net/ens3/queues/rx-0"
  printf 'tcp_bbr\nsch_fq\n' > "$d/etc/modules-load.d/vpsforge.conf"
  printf 'net.core.default_qdisc=fq\n' > "$d/etc/sysctl.d/99-vpsforge-net.conf"
  echo 1500 > "$d/sys/class/net/ens3/mtu"; echo 1000 > "$d/sys/class/net/ens3/tx_queue_len"
  echo f > "$d/sys/class/net/ens3/queues/rx-0/rps_cpus"
  echo '[{"name":"vpn1","status":"Running","config":{"user.vpsforge.vpn":"51990"},"state":{"network":{"eth0":{"addresses":[{"family":"inet","address":"10.0.0.5"}]}}}}]' > "$d/list.json"
  echo 8001 > "$d/handle"
  # one stub for every tool: it logs the call and answers from files in $T
  cat > "$d/bin/stub" <<'EOF_STUB'
#!/bin/sh
tool=${0##*/}
echo "$tool $*" >> "$T/calls"
case "$tool $*" in
  "id -u") echo 0 ;;
  "uname -r") echo 6.8.0 ;;
  "sysctl -n net.core.default_qdisc") echo fq ;;
  "sysctl -n "*) echo bbr ;;
  "ip -4 route show default") echo "default via 10.0.0.1 dev ens3" ;;
  "ip -o link show wg0") if [ -f "$T/wg.down" ]; then echo "3: wg0: <POINTOPOINT> mtu 1340"; else echo "3: wg0: <POINTOPOINT,UP> mtu 1340"; fi ;;
  "ip link show wg0") exit 0 ;;
  "ip link show awg0") exit 1 ;;
  "ethtool -g ens3") printf 'Ring parameters for ens3:\nPre-set maximums:\nRX:\t\t4096\nCurrent hardware settings:\nRX:\t\t512\n' ;;
  "tc qdisc show dev "*) echo "qdisc fq $(cat "$T/handle"): root refcnt $$ limit 10000p" ;;
  "ss -H -lntu") printf 'tcp LISTEN 0 128 0.0.0.0:22 0.0.0.0:*\nudp UNCONN 0 0 0.0.0.0:45123 0.0.0.0:*\n' ;;
  "iptables -t nat -S") echo "-P PREROUTING ACCEPT"; [ -f "$T/nat.gone" ] || echo "-A PREROUTING -p tcp --dport 51990 -j DNAT --to-destination 10.0.0.5:51990" ;;
  "iptables -t filter -S") echo "-A VPSF_SBB -m mark --mark 0x1 -j REJECT" ;;
  "incus list --format json") cat "$T/list.json" ;;
  "incus exec "*) [ -f "$T/exec.fail" ] && exit 1; shift 3; "$@" ;;
  "systemctl is-active "*) echo active ;;
esac
exit 0
EOF_STUB
  for out in id uname sysctl ip tc ethtool ss iptables ip6tables nft systemctl pgrep swapon wg awg incus; do cp "$d/bin/stub" "$d/bin/$out"; done
  # On Windows "python3" can be a Store shortcut that only fails; the script under test is a child process
  command python3 -c 1 >/dev/null 2>&1 || printf '#!/bin/sh\nexec python "$@"\n' > "$d/bin/python3"
  chmod +x "$d/bin/"*

  out=$(T="$d" PATH="$d/bin:$PATH" RC_ETC="$d/etc" RC_SYS="$d/sys" bash "$ROOT/scripts/reboot-check.sh" save "$d/before" 2>&1); rc=$?
  t "reboot-check: saves the state" "0 yes" "$rc $([ -s "$d/before" ] && echo yes)"
  t "reboot-check: server, card and VPS lines are there" "yes yes yes yes yes" \
    "$(for out in 'host| module tcp_bbr loaded' 'host| module sch_fq missing' 'card ens3| queue-dir rx-0 rps=f' 'vps vpn1| link wg0 up' 'vps vpn1| rule iptables nat -A PREROUTING'; do grep -q -F "$out" "$d/before" && printf 'yes ' || printf 'no '; done | sed 's/ $//')"
  t "reboot-check: ring sizes keep their values" 2 "$(grep -c -x -E 'card ens3\| ring (max RX: 4096|now RX: 512)' "$d/before")"
  t "reboot-check: short-lived UDP ports and the sing-box blocks are left out" 0 "$(grep -c -E '45123|VPSF_SBB' "$d/before")"

  echo 8007 > "$d/handle"
  out=$(T="$d" PATH="$d/bin:$PATH" RC_ETC="$d/etc" RC_SYS="$d/sys" bash "$ROOT/scripts/reboot-check.sh" compare "$d/before" 2>&1); rc=$?
  t "reboot-check: other handle numbers are no difference" "0 1" "$rc $(grep -c '^OK' <<< "$out")"

  : > "$d/wg.down"; : > "$d/nat.gone"; rmdir "$d/sys/module/tcp_bbr"
  out=$(T="$d" PATH="$d/bin:$PATH" RC_ETC="$d/etc" RC_SYS="$d/sys" bash "$ROOT/scripts/reboot-check.sh" compare "$d/before" 2>&1); rc=$?
  t "reboot-check: a tunnel down, a lost NAT rule and a lost module are reported" "1 1 1 1" \
    "$rc $(grep -c '^+ vps vpn1| link wg0 DOWN' <<< "$out") $(grep -c '^- vps vpn1| rule iptables nat -A PREROUTING' <<< "$out") $(grep -c '^+ host| module tcp_bbr missing' <<< "$out")"

  : > "$d/exec.fail"
  out=$(T="$d" PATH="$d/bin:$PATH" RC_ETC="$d/etc" RC_SYS="$d/sys" bash "$ROOT/scripts/reboot-check.sh" save "$d/broken" 2>&1); rc=$?
  t "reboot-check: a VPS that cannot be read is named, the rest is saved" "0 1" "$rc $(grep -c -x 'vps vpn1| could not be read inside' "$d/broken")"

  t "reboot-check: calls nothing that changes a machine" 0 \
    "$(grep -c -E '^(ip6?tables .*-(A|D|I|F|N|X|Z|P|R)( |$)|ip6?tables .*-L|tc .*(add|replace|del|change)|sysctl -w|sysctl -q|ethtool -(K|G|L|s)|ip .*(set|add|del|replace|flush)( |$)|systemctl (start|stop|restart|reload|enable|disable|daemon-reload)|incus (start|stop|restart|delete|config set|config unset|config device)|nft (add|delete|flush|insert))' "$d/calls")"
  rm -rf "$d"
}
