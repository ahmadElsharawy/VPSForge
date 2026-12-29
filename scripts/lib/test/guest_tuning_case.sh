#!/bin/bash
# The VPS's own network settings, set by apply.sh. With root and namespaces: a new network namespace (what a container gets) does
# not have the server's values, and after apply.sh it has them. Without: the file and the sysctl calls only.
guest_tuning_case() {
  local d f run got
  d=$(mktemp -d)
  mkdir -p "$d/bin" "$d/sysctl.d" "$d/none"
  vpn_guest_apply_script | sed -e "s#/etc/vpsforge-vpn#$d#g" -e "s#/run/systemd/system#$d/none/x#g" -e "s#/etc/sysctl.d#$d/sysctl.d#g" > "$d/apply.sh"
  printf 'key\n' > "$d/server.key"; printf 'ab\n' > "$d/short.id"; : > "$d/hy.crt"; : > "$d/hy.key"; : > "$d/devices.txt"
  for f in xray hysteria ip curl pkill; do printf '#!/bin/sh\nexit 0\n' > "$d/bin/$f"; done
  chmod +x "$d/bin/"*
  cat > "$d/ns.sh" <<'EOT'
K="net.ipv4.tcp_slow_start_after_idle net.ipv4.tcp_mtu_probing net.ipv4.tcp_fastopen net.ipv4.tcp_tw_reuse net.ipv4.tcp_fin_timeout net.ipv4.tcp_max_syn_backlog"
sysctl -q -w net.ipv4.tcp_max_syn_backlog=512
PORT=8443 SNI=example.com API=10085 TLS_PORT=18443 HY_PORT=18444 HY_MASQ=https://example.com sh "$1/apply.sh" >/dev/null 2>&1
for k in $K; do printf '%s ' "$(sysctl -n $k)"; done
# after a reboot of the VPS the file gives the same
unshare -n sh -c 'sysctl -q -p "$1/sysctl.d/99-vpsforge-vpn.conf" >/dev/null 2>&1; for k in $2; do printf "%s " "$(sysctl -n $k)"; done' x "$1" "$K"
EOT
  if [ "$(id -u)" = 0 ] && unshare -n sysctl -q -w net.ipv4.tcp_mtu_probing=0 >/dev/null 2>&1; then
    got=$(PATH="$d/bin:$PATH" unshare -n sh "$d/ns.sh" "$d")
    t "VPN VPS tuning: a new network namespace gets the speed settings, and again after a reboot" "0 1 3 1 15 8192 0 1 3 1 15 8192 " "$got"
  else
    PATH="$d/bin:$PATH" PORT=8443 SNI=example.com API=10085 TLS_PORT=18443 HY_PORT=18444 HY_MASQ=https://example.com sh "$d/apply.sh" >/dev/null 2>&1
    t "VPN VPS tuning: the speed settings are in the VPS's own file" 5 "$(grep -cxE 'net.ipv4.tcp_(slow_start_after_idle=0|mtu_probing=1|fastopen=3|tw_reuse=1|fin_timeout=15)' "$d/sysctl.d/99-vpsforge-vpn.conf")"
  fi
  if grep -qw bbr /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null; then
    t "VPN VPS tuning: a paused download holds 3 MB received and 256 KB to send at most" 2 "$(grep -cxE 'net.ipv4.tcp_(rmem=4096 131072 3145728|notsent_lowat=262144)' "$d/sysctl.d/99-vpsforge-vpn.conf")"
  fi
  rm -rf "$d"
}
