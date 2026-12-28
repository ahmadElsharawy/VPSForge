#!/bin/bash
# Offline test: plain VLESS+TLS is served by sing-box when it is there and by Xray otherwise, never by both, and it goes back
# to Xray when sing-box does not start or does not listen.
tls_by_case() {
  local d tool
  d=$(mktemp -d)
  mkdir -p "$d/bin" "$d/sysctl.d"
  for tool in hysteria systemctl iptables sysctl ip pkill openssl nohup sleep; do printf '#!/bin/sh\nexit 0\n' > "$d/bin/$tool"; done
  printf '#!/bin/sh\n[ "$1" = version ] && echo "Xray 1"\nexit 0\n' > "$d/bin/xray"
  printf '#!/bin/sh\n# v1\nexit 0\n' > "$d/bin/sing-box"
  printf '#!/bin/sh\n[ -f "%s/deaf" ] || echo "LISTEN 0 1 *:18443"\n' "$d" > "$d/bin/ss"
  chmod +x "$d/bin/"*
  vpn_guest_apply_script | sed -e '/^PATH=/d' -e "s#/etc/vpsforge-vpn#$d#g" -e "s#/etc/sysctl.d#$d/sysctl.d#g" \
    -e "s#/run/systemd/system#$d/no-systemd#g" -e "s#/usr/local/bin/sing-box#$d/bin/sing-box#g" > "$d/apply.sh"
  printf '#!/bin/sh\nexit $(cat "%s/sbrc")\n' "$d" > "$d/sb_apply.sh"
  echo 0 > "$d/sbrc"
  for tool in server.key short.id tls.crt tls.key hy.crt hy.key server.pub; do echo x > "$d/$tool"; done
  echo "phone|11111111-1111-1111-1111-111111111111|||||0|on" > "$d/devices.txt"
  tls_run() {
    PATH="$d/bin:$PATH" PORT=8443 SNI=example.com API=10085 TLS_PORT=18443 HY_PORT=18444 HY_MASQ=https://example.com SB_PORT="$1" \
      sh "$d/apply.sh" >/dev/null 2>&1 </dev/null
    echo "$(cat "$d/tls_by") $(grep -c vless-tls-in "$d/config.json") $(python3 -c 'import json,sys; json.load(open(sys.argv[1])); print("json")' "$d/config.json" | tr -d '\r')"
  }
  t "tls: without sing-box Xray serves it" "xray 1 json" "$(tls_run "")"
  t "tls: with sing-box Xray leaves the port" "sb 0 json" "$(tls_run 18445)"
  echo 1 > "$d/sbrc"
  t "tls: sing-box failed, Xray has it back" "xray 1 json" "$(tls_run 18445)"
  echo 0 > "$d/sbrc"
  t "tls: it stays with Xray while nothing changed" "xray 1 json" "$(tls_run 18445)"
  printf '#!/bin/sh\n# v2\nexit 0\n' > "$d/bin/sing-box"
  t "tls: a new sing-box is tried again" "sb 0 json" "$(tls_run 18445)"
  : > "$d/deaf"
  printf '#!/bin/sh\n# v3\nexit 0\n' > "$d/bin/sing-box"
  t "tls: sing-box runs but does not listen, Xray has it back" "xray 1 json" "$(tls_run 18445)"
  unset -f tls_run
  rm -rf "$d"
}
