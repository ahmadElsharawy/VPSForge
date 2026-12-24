#!/bin/bash
# Offline test: a new TLS certificate (Edit menu: new site name or new keys) reaches the running Xray at once; it used to
# go on with the old one until its own hourly look at the file. Nothing new, no restart.
tls_cert_case() {
  local d f
  d=$(mktemp -d); mkdir -p "$d/bin" "$d/systemd" "$d/run-systemd" "$d/sysctl.d" "$d/proc/7"; echo xray > "$d/proc/7/comm"
  vpn_guest_apply_script | sed -e "s#/etc/vpsforge-vpn#$d#g" -e "s#/etc/systemd/system#$d/systemd#g" \
    -e "s#/run/systemd/system#$d/run-systemd#g" -e "s#/etc/sysctl.d#$d/sysctl.d#g" -e "s#/proc/\[0-9\]\*/comm#$d/proc/*/comm#g" > "$d/apply.sh"
  printf 'key\n' > "$d/server.key"; printf 'ab\n' > "$d/short.id"; : > "$d/hy.crt"; : > "$d/hy.key"; echo one > "$d/tls.crt"
  for f in xray hysteria ip sysctl curl sleep ss; do printf '#!/bin/sh\nexit 0\n' > "$d/bin/$f"; done
  printf '#!/bin/sh\ncase "$*" in "restart vpsforge-vpn") echo r >> "%s/restarts" ;; esac\n' "$d" > "$d/bin/systemctl"
  chmod +x "$d/bin/"*; : > "$d/restarts"; echo 'alice|id|full|||0|0|on' > "$d/devices.txt"
  xcert() { PATH="$d/bin:$PATH" PORT=8443 SNI=example.com API=10085 TLS_PORT=18443 HY_PORT=18444 HY_MASQ=https://example.com sh "$d/apply.sh" >/dev/null 2>&1; echo "$? $(wc -l < "$d/restarts" | tr -d ' ')" >> "$d/r"; }
  xcert; xcert; echo two > "$d/tls.crt"; xcert; xcert
  t "tls certificate: a new one restarts Xray once" "0 1|0 1|0 2|0 2|" "$(tr '\n' '|' < "$d/r")"
  unset -f xcert; rm -rf "$d"
}
