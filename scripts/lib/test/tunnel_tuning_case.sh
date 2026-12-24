#!/bin/bash
# Offline test: wg_apply.sh and awg_apply.sh (run inside the VPS) turn off the fq queue and the UDP GRO forwarding that an
# unreleased version set, and touch neither where they are off already.
tunnel_tuning_case() {
  local d p tool
  d=$(mktemp -d)
  mkdir -p "$d/bin"
  for tool in wg awg iptables sysctl; do
    printf '#!/bin/sh\ncase "$1" in genkey|pubkey) echo key ;; esac\nexit 0\n' > "$d/bin/$tool"
  done
  cat > "$d/bin/ip" <<'EOF_IP'
#!/bin/sh
case "$*" in
  "-4 route show default") echo "default via 10.1.1.1 dev eth7" ;;
  "-d link show awg0") echo "3: awg0: amneziawg" ;;
esac
exit 0
EOF_IP
  cat > "$d/bin/tc" <<'EOF_TC'
#!/bin/sh
echo "tc $*" >> "$T/calls"
[ "$2" != show ] || { [ -f "$T/on" ] && echo "qdisc fq 8006: dev $4 root refcnt 2" || echo "qdisc noqueue 0: dev $4 root refcnt 2"; }
EOF_TC
  cat > "$d/bin/ethtool" <<'EOF_ET'
#!/bin/sh
echo "ethtool $*" >> "$T/calls"
[ "$1" != -k ] || { [ -f "$T/on" ] && echo "rx-udp-gro-forwarding: on" || echo "rx-udp-gro-forwarding: off"; }
EOF_ET
  chmod +x "$d/bin/"*
  for p in wg awg; do
    "vpn_guest_${p}_script" | sed -e '/^PATH=/d' -e "s#/etc/vpsforge-vpn#$d#g" -e "s#/run/systemd/system#$d/no-systemd#g" > "$d/${p}_apply.sh"
    run() { : > "$d/calls"; T="$d" PATH="$d/bin:$PATH" WG_PORT=51820 AWG_PORT=51821 sh "$d/${p}_apply.sh" >/dev/null 2>&1; }
    rm -f "$d/on"; run
    t "$p: tunnel settings that are off stay untouched" 0 "$(grep -c -E ' (replace|add|del) |-K' "$d/calls")"
    : > "$d/on"; run
    t "$p: the fq queue goes" 1 "$(grep -c -x "tc qdisc del dev ${p}0 root" "$d/calls")"
    t "$p: UDP GRO forwarding goes" 1 "$(grep -c -x "ethtool -K eth7 rx-udp-gro-forwarding off" "$d/calls")"
  done
  unset -f run
  rm -rf "$d"
}
