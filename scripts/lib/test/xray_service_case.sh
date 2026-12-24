#!/bin/bash
# Offline tests: apply.sh restarts Xray for a new service file or a new Xray version, not otherwise, and goes back to the
# old service file when Xray does not start with the new one.
xray_service_case() {
  local d f
  d=$(mktemp -d)
  mkdir -p "$d/bin" "$d/systemd" "$d/run-systemd" "$d/sysctl.d" "$d/proc/7"
  echo xray > "$d/proc/7/comm"
  vpn_guest_apply_script | sed -e "s#/etc/vpsforge-vpn#$d#g" -e "s#/etc/systemd/system#$d/systemd#g" \
    -e "s#/run/systemd/system#$d/run-systemd#g" -e "s#/etc/sysctl.d#$d/sysctl.d#g" -e "s#/proc/\[0-9\]\*/comm#$d/proc/*/comm#g" > "$d/apply.sh"
  printf 'key\n' > "$d/server.key"; printf 'ab\n' > "$d/short.id"; : > "$d/hy.crt"; : > "$d/hy.key"
  printf 'alice|uuid-a|reality|0|0|0|0|on\n' > "$d/devices.txt"
  for f in hysteria ip sysctl curl sleep; do printf '#!/bin/sh\nexit 0\n' > "$d/bin/$f"; done
  printf '#!/bin/sh\n[ "$1" != version ] || cat "$XD/ver"\n' > "$d/bin/xray"
  # Xray is up unless its service file is the one marked bad
  cat > "$d/bin/systemctl" <<'EOT'
#!/bin/sh
case "$*" in
  "reset-failed vpsforge-vpn") rm -f "$XD/limit" ;;
  "restart vpsforge-vpn") [ ! -f "$XD/limit" ] || exit 1; echo r >> "$XD/restarts" ;;
  "is-active --quiet vpsforge-vpn") [ ! -f "$XD/bad" ] || grep -q "^# old" "$XD/systemd/vpsforge-vpn.service" ;;
esac
EOT
  chmod +x "$d/bin/"*; echo "Xray 1" > "$d/ver"; : > "$d/restarts"
  xrun() { PATH="$d/bin:$PATH" XD="$d" PORT=8443 SNI=example.com API=10085 TLS_PORT=18443 HY_PORT=18444 HY_MASQ=https://example.com sh "$d/apply.sh" >/dev/null 2>&1; wc -l < "$d/restarts" | tr -d ' '; }
  f="$d/systemd/vpsforge-vpn.service"
  t "xray service: written and started, then left alone" "1 1" "$(xrun) $(xrun)"
  t "xray service: a new Xray version restarts it once" "2 2" "$(echo "Xray 2" > "$d/ver"; xrun) $(xrun)"
  echo "# old" > "$f"; rm -f "$d/xray.sig"
  t "xray service: an older file is replaced" "3 1" "$(xrun) $(grep -c '^ExecStart=/usr/local/bin/xray run' "$f")"
  echo "# old" > "$f"; rm -f "$d/xray.sig"; : > "$d/bad"
  t "xray service: it does not start with the new file: back to the old one, no retry loop" "5 # old 5" "$(xrun) $(cat "$f") $(xrun)"
  rm -f "$d/bad" "$d/xray.sig"; : > "$d/limit"
  t "xray service: systemd refused more starts after a crash loop: the good one still starts" "6" "$(xrun)"
  unset -f xrun; rm -rf "$d"
}
