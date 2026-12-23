#!/bin/bash
# Offline test: wg_apply.sh and awg_apply.sh (run inside the VPS) set the fq queue on their tunnel and UDP GRO
# forwarding on the VPS's default network card at every start, and a refusal of either does not fail them.
tunnel_tuning_case() {
  local d p rc out tool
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
  printf '#!/bin/sh\necho "tc $*" >> "$T/calls"\n[ ! -f "$T/refuse" ]\n' > "$d/bin/tc"
  printf '#!/bin/sh\necho "ethtool $*" >> "$T/calls"\n[ ! -f "$T/refuse" ]\n' > "$d/bin/ethtool"
  chmod +x "$d/bin/"*
  for p in wg awg; do
    "vpn_guest_${p}_script" | sed -e '/^PATH=/d' -e "s#/etc/vpsforge-vpn#$d#g" -e "s#/run/systemd/system#$d/no-systemd#g" > "$d/${p}_apply.sh"
    : > "$d/calls"; rm -f "$d/refuse"
    out=$(T="$d" PATH="$d/bin:$PATH" WG_PORT=51820 AWG_PORT=51821 sh "$d/${p}_apply.sh" 2>&1); rc=$?
    t "$p: fq queue on ${p}0" 1 "$(grep -c -x "tc qdisc replace dev ${p}0 root fq" "$d/calls")"
    t "$p: UDP GRO forwarding on the default-route card" 1 "$(grep -c -x "ethtool -K eth7 rx-udp-gro-forwarding on" "$d/calls")"
    : > "$d/refuse"
    out=$(T="$d" PATH="$d/bin:$PATH" WG_PORT=51820 AWG_PORT=51821 sh "$d/${p}_apply.sh" 2>&1)
    t "$p: a refused setting is reported and does not fail the script" "$rc 2" "$? $(grep -c '^WARNING' <<< "$out")"
  done
  t "new VPN VPSs get ethtool (apt, apk, dnf)" 3 "$(declare -f _vpn_install_guest | grep -E 'apt-get .*install -y|apk add|dnf install -y' | grep -c ' ethtool')"
  rm -rf "$d"
}
