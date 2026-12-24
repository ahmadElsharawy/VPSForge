#!/bin/bash
# Offline test: what changes in the VPS's own private addresses (tunnels up in another order after a reboot, a Docker network)
# is no new VPN configuration, so the next device change restarts nothing; a new public address is one.
blocked_ips_case() {
  local d f
  d=$(mktemp -d)
  mkdir -p "$d/bin" "$d/systemd" "$d/run-systemd" "$d/sysctl.d" "$d/proc/7"
  echo xray > "$d/proc/7/comm"
  vpn_guest_apply_script | sed -e "s#/etc/vpsforge-vpn#$d#g" -e "s#/etc/systemd/system#$d/systemd#g" \
    -e "s#/run/systemd/system#$d/run-systemd#g" -e "s#/etc/sysctl.d#$d/sysctl.d#g" -e "s#/proc/\[0-9\]\*/comm#$d/proc/*/comm#g" > "$d/apply.sh"
  printf 'key\n' > "$d/server.key"; printf 'ab\n' > "$d/short.id"; : > "$d/hy.crt"; : > "$d/hy.key"
  for f in xray hysteria sysctl curl sleep; do printf '#!/bin/sh\nexit 0\n' > "$d/bin/$f"; done
  printf '#!/bin/sh\ncase "$*" in *route*) echo "default via 10.0.0.1 dev eth0" ;; *addr*) cat "$XD/addrs" ;; esac\n' > "$d/bin/ip"
  printf '#!/bin/sh\n[ "$1" != restart ] || echo "$2" >> "$XD/restarts"\n' > "$d/bin/systemctl"
  chmod +x "$d/bin/"*; : > "$d/restarts"
  printf 'alice|uuid-a|full|||0|0|on\n' > "$d/devices.txt"
  addrs() { local a n=2; : > "$d/addrs"; for a in "$@"; do echo "$n: ${a%%=*}    inet ${a#*=}/24 scope global ${a%%=*}" >> "$d/addrs"; n=$((n + 1)); done; }
  brun() { PATH="$d/bin:$PATH" XD="$d" HOST_IP=9.9.9.9 PORT=8443 SNI=example.com API=10085 TLS_PORT=18443 HY_PORT=18444 HY_MASQ=https://example.com sh "$d/apply.sh" >/dev/null 2>&1; sort "$d/restarts" | uniq -c | awk '{ printf "%s%s:%s", s, $2, $1; s = " " }'; }
  addrs eth0=10.0.0.5 wg0=10.66.66.1 awg0=10.77.77.1
  t "blocked addresses: the first apply starts both" "vpsforge-hy2:1 vpsforge-vpn:1" "$(brun)"
  addrs eth0=10.0.0.5 awg0=10.77.77.1 wg0=10.66.66.1; echo 'bob|uuid-b|full|||0|0|on' >> "$d/devices.txt"
  t "blocked addresses: the tunnels came up in another order after a reboot: a new device restarts nothing" "vpsforge-hy2:1 vpsforge-vpn:1" "$(brun)"
  addrs eth0=10.0.0.5 docker0=172.17.0.1 awg0=10.77.77.1; echo 'carol|uuid-c|full|||0|0|on' >> "$d/devices.txt"
  t "blocked addresses: a Docker network, or a tunnel that is down: nothing restarts" "vpsforge-hy2:1 vpsforge-vpn:1" "$(brun)"
  t "blocked addresses: this server's public address is still blocked in both" "9.9.9.9 1 1" "$(cat "$d/blocked_ips.txt") $(grep -c '"9.9.9.9"' "$d/config.json") $(grep -c 'reject(9.9.9.9)' "$d/hy.yaml")"
  addrs eth0=10.0.0.5 eth1=172.32.0.1
  t "blocked addresses: a new public address of this VPS is blocked and applied" "vpsforge-hy2:2 vpsforge-vpn:2 172.32.0.1 9.9.9.9" "$(brun) $(tr '\n' ' ' < "$d/blocked_ips.txt" | sed 's/ $//')"
  unset -f addrs brun; rm -rf "$d"
}
