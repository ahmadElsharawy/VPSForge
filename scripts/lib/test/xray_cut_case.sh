#!/bin/bash
# Offline test: a device taken out of a running Xray loses its open connections too, only its own addresses are touched, and
# Xray is restarted when they cannot be closed. The fake xray keeps who is online in a file; the fake ss takes them out.
xray_cut_case() {
  local d f
  d=$(mktemp -d)
  mkdir -p "$d/bin" "$d/systemd" "$d/run-systemd" "$d/sysctl.d" "$d/proc/7"
  echo xray > "$d/proc/7/comm"
  vpn_guest_apply_script | sed -e "s#/etc/vpsforge-vpn#$d#g" -e "s#/etc/systemd/system#$d/systemd#g" \
    -e "s#/run/systemd/system#$d/run-systemd#g" -e "s#/etc/sysctl.d#$d/sysctl.d#g" -e "s#/proc/\[0-9\]\*/comm#$d/proc/*/comm#g" > "$d/apply.sh"
  printf 'key\n' > "$d/server.key"; printf 'ab\n' > "$d/short.id"; : > "$d/hy.crt"; : > "$d/hy.key"
  for f in hysteria ip sysctl curl sleep; do printf '#!/bin/sh\nexit 0\n' > "$d/bin/$f"; done
  cat > "$d/bin/xray" <<'EOT'
#!/bin/sh
# online.txt: name|address, one line per address that has an open connection
case "$1 $2" in
  "api statsonlineiplist")
    grep -q "^$5|" "$XD/online.txt" || grep -q "^$5\$" "$XD/seen.txt" || { echo "failed to get stats: rpc error: code = NotFound desc = user>>>$5>>>online not found."; exit 1; }
    echo "$5" >> "$XD/seen.txt"
    echo "{"; echo '    "ips": {'; awk -F'|' -v n="$5" '$1 == n { printf "%s        \"%s\": 1798139383", c, $2; c = ",\n" } END { print "" }' "$XD/online.txt"; echo "    },"; echo "    \"name\": \"user>>>$5>>>online\""; echo "}" ;;
  "api rmu") echo "$5" >> "$XD/removed" ;;
esac
exit 0
EOT
  cat > "$d/bin/ss" <<'EOT'
#!/bin/sh
echo "$*" >> "$XD/ss.log"
[ ! -f "$XD/ss.fail" ] || exit 0
[ "$1 $2" = "-K dst" ] || exit 1
grep -v "|$3\$" "$XD/online.txt" > "$XD/online.new"; mv -f "$XD/online.new" "$XD/online.txt"
EOT
  cat > "$d/bin/systemctl" <<'EOT'
#!/bin/sh
case "$*" in "restart vpsforge-vpn") echo r >> "$XD/restarts"; : > "$XD/online.txt" ;; esac
EOT
  chmod +x "$d/bin/"*; : > "$d/restarts"; : > "$d/seen.txt"; : > "$d/ss.log"; : > "$d/online.txt"
  xcut() { PATH="$d/bin:$PATH" XD="$d" PORT=8443 SNI=example.com API=10085 TLS_PORT=18443 HY_PORT=18444 HY_MASQ=https://example.com sh "$d/apply.sh" >/dev/null 2>&1; }
  printf '%s|uuid|full|||0|0|on\n' alice bob carol dave > "$d/devices.txt"; sed -i 's/^\([a-z]*\)|uuid/\1|uuid-\1/' "$d/devices.txt"
  xcut
  printf '%s\n' "alice|5.5.5.5" "bob|6.6.6.6" "bob|7.7.7.7" "dave|8.8.4.4" > "$d/online.txt"
  sed -i 's/^\(bob|.*\)|on$/\1|off-data/' "$d/devices.txt"; xcut
  t "xray cut: a device over its limit loses its open connections, the others keep theirs, no restart" "alice|5.5.5.5 dave|8.8.4.4 1" "$(tr '\n' ' ' < "$d/online.txt")$(wc -l < "$d/restarts" | tr -d ' ')"
  t "xray cut: only that device's addresses, on both ports" "4 0" "$(grep -cE '^-K dst (6\.6\.6\.6|7\.7\.7\.7) sport = :(8443|18443)$' "$d/ss.log") $(grep -vcE '6\.6\.6\.6|7\.7\.7\.7' "$d/ss.log")"
  sed -i '/^carol/d' "$d/devices.txt"; : > "$d/ss.log"; xcut
  t "xray cut: a device that never connected is just removed" "0 1" "$(wc -l < "$d/ss.log" | tr -d ' ') $(wc -l < "$d/restarts" | tr -d ' ')"
  : > "$d/ss.fail"; sed -i '/^alice/d' "$d/devices.txt"; xcut
  t "xray cut: when they cannot be closed Xray is restarted" "2 0" "$(wc -l < "$d/restarts" | tr -d ' ') $(grep -c alice "$d/online.txt")"
  unset -f xcut; rm -rf "$d"
}
