#!/bin/bash
# Offline tests for Hysteria2 hot reload (no restart on add/remove, API kick, fail-closed restart,
# restart on config/binary/cert/key change, retry after failed restart, and hy_collect.sh usage accounting).
hy2_hot_case() {
  local d sec out rc_cnt k_cnt k_last u_snap
  d=$(mktemp -d)
  mkdir -p "$d/bin" "$d/systemd" "$d/run-systemd" "$d/sysctl.d"
  vpn_guest_apply_script | sed \
    -e "s#/etc/vpsforge-vpn#$d#g" \
    -e "s#/etc/systemd/system#$d/systemd#g" \
    -e "s#/run/systemd/system#$d/run-systemd#g" \
    -e "s#/etc/sysctl.d#$d/sysctl.d#g" \
    > "$d/apply.sh"
  vpn_guest_hy_collect_script | sed "s#/etc/vpsforge-vpn#$d#g" > "$d/hy_collect.sh"
  printf 'fake-server-key\n' > "$d/server.key"
  printf '0123456789abcdef\n' > "$d/short.id"
  printf 'cert-v1\n' > "$d/hy.crt"
  printf 'key-v1\n' > "$d/hy.key"
  printf '#!/bin/sh\nexit 0\n' > "$d/bin/xray"
  printf '#!/bin/sh\n# v1\nexit 0\n' > "$d/bin/hysteria"
  printf '#!/bin/sh\nexit 0\n' > "$d/bin/ip"
  printf '#!/bin/sh\nexit 0\n' > "$d/bin/sysctl"
  cat > "$d/bin/systemctl" <<'EOF_SC'
#!/bin/sh
case "$1" in
  is-active)
    svc="$2"
    [ "$2" = "--quiet" ] && svc="$3"
    [ "$svc" = "vpsforge-hy2" ] && [ -f "$HY_TEST_DIR/hy2.active" ] && exit 0
    exit 3
    ;;
  restart)
    if [ "$2" = "vpsforge-hy2" ]; then
      echo restart >> "$HY_TEST_DIR/hy2.restarts"
      [ -f "$HY_TEST_DIR/restart.fail" ] && exit 1
      : > "$HY_TEST_DIR/hy2.active"
    fi
    exit 0
    ;;
  stop)
    if [ "$2" = "vpsforge-hy2" ]; then
      echo stop >> "$HY_TEST_DIR/hy2.stops"
      rm -f "$HY_TEST_DIR/hy2.active"
    fi
    exit 0
    ;;
esac
exit 0
EOF_SC
  cat > "$d/bin/curl" <<'EOF_CU'
#!/bin/sh
method=GET; auth=""; data=""; url=""
while [ $# -gt 0 ]; do
  case "$1" in
    -X) method=$2; shift 2 ;;
    -H) case "$2" in Authorization:*) auth=${2#"Authorization: "} ;; esac; shift 2 ;;
    -d) data=$2; shift 2 ;;
    --max-time) shift 2 ;;
    -*) shift ;;
    *) url=$1; shift ;;
  esac
done
case "$url" in
  */kick)
    cp -f "$HY_TEST_DIR/hy_users.txt" "$HY_TEST_DIR/users_at_kick.txt" 2>/dev/null || true
    printf '%s|%s|%s|%s\n' "$method" "$auth" "$data" "$url" >> "$HY_TEST_DIR/kick.log"
    [ -f "$HY_TEST_DIR/kick.fail" ] && exit 22
    exit 0
    ;;
  */traffic*)
    printf '%s|%s|%s\n' "$method" "$auth" "$url" >> "$HY_TEST_DIR/traffic.log"
    [ -f "$HY_TEST_DIR/traffic.fail" ] && exit 22
    cat "$HY_TEST_DIR/traffic.json" 2>/dev/null || printf '{}'
    case "$url" in *clear=1*) printf '{}' > "$HY_TEST_DIR/traffic.json" ;; esac
    exit 0
    ;;
esac
exit 1
EOF_CU
  chmod +x "$d/bin/"*

  # 1) Initial start with one device
  printf 'alice|uuid-a|reality|0|0|0|0|on\n' > "$d/devices.txt"
  out=$(PATH="$d/bin:$PATH" HY_TEST_DIR="$d" PORT=8443 SNI=example.com API=10085 TLS_PORT=18443 HY_PORT=18444 HY_MASQ=https://example.com sh "$d/apply.sh" 2>&1)
  sec=$(cat "$d/hy_api.secret" 2>/dev/null || true)
  rc_cnt=$([ -f "$d/hy2.restarts" ] && wc -l < "$d/hy2.restarts" | tr -d ' ' || echo 0)
  t "hy2: initial apply starts service once" "1" "$rc_cnt"
  t "hy2: trafficStats secret generated and never printed" "yes" "$(if [ -n "$sec" ]; then case "$out" in *"$sec"*) echo no ;; *) echo yes ;; esac; else echo no; fi)"
  t "hy2: hy.yaml configures trafficStats listen and secret" "yes" "$(grep -q '^trafficStats:$' "$d/hy.yaml" && grep -q 'listen: 127\.0\.0\.1:10086$' "$d/hy.yaml" && grep -q -F "secret: \"$sec\"" "$d/hy.yaml" && echo yes || echo no)"

  # 2) Adding a device must not restart or kick
  printf 'alice|uuid-a|reality|0|0|0|0|on\nbob|uuid-b|reality|0|0|0|0|on\n' > "$d/devices.txt"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  rc_cnt=$(wc -l < "$d/hy2.restarts" | tr -d ' ')
  k_cnt=$([ -f "$d/kick.log" ] && wc -l < "$d/kick.log" | tr -d ' ' || echo 0)
  t "hy2: adding a device does not restart" "1" "$rc_cnt"
  t "hy2: adding a device does not kick" "0" "$k_cnt"
  t "hy2: added device written to hy_users.txt" "1" "$(grep -c '^bob|uuid-b$' "$d/hy_users.txt" || true)"

  # 3) Removing a device writes hy_users.txt first, then kicks only that name without restart
  printf 'alice|uuid-a|reality|0|0|0|0|on\n' > "$d/devices.txt"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  rc_cnt=$(wc -l < "$d/hy2.restarts" | tr -d ' ')
  k_last=$(tail -n 1 "$d/kick.log" 2>/dev/null || true)
  t "hy2: removing a device does not restart" "1" "$rc_cnt"
  t "hy2: removing a device kicks exactly that name" "POST|$sec|[\"bob\"]|http://127.0.0.1:10086/kick" "$k_last"
  t "hy2: hy_users.txt updated before /kick is called" "yes" "$([ -f "$d/users_at_kick.txt" ] && grep -q '^alice|uuid-a$' "$d/users_at_kick.txt" && ! grep -q '^bob|' "$d/users_at_kick.txt" && echo yes || echo no)"

  # 4) Changing a device id or switching it off kicks it without restart
  printf 'alice|uuid-a|reality|0|0|0|0|on\ncarol|uuid-c|reality|0|0|0|0|on\n' > "$d/devices.txt"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  printf 'alice|uuid-a|reality|0|0|0|0|on\ncarol|uuid-c2|reality|0|0|0|0|on\n' > "$d/devices.txt"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  rc_cnt=$(wc -l < "$d/hy2.restarts" | tr -d ' ')
  k_last=$(tail -n 1 "$d/kick.log" 2>/dev/null || true)
  t "hy2: changing device id kicks without restart" "1 POST|$sec|[\"carol\"]|http://127.0.0.1:10086/kick" "$rc_cnt $k_last"
  printf 'alice|uuid-a|reality|0|0|0|0|on\ncarol|uuid-c2|reality|0|0|0|0|off-data\n' > "$d/devices.txt"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  rc_cnt=$(wc -l < "$d/hy2.restarts" | tr -d ' ')
  k_last=$(tail -n 1 "$d/kick.log" 2>/dev/null || true)
  t "hy2: switching device off kicks without restart" "1 POST|$sec|[\"carol\"]|http://127.0.0.1:10086/kick" "$rc_cnt $k_last"

  # 5) Failed kick falls back to restarting the service (fail closed)
  printf 'alice|uuid-a|reality|0|0|0|0|on\ndave|uuid-d|reality|0|0|0|0|on\n' > "$d/devices.txt"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  printf 'alice|uuid-a|reality|0|0|0|0|on\n' > "$d/devices.txt"
  : > "$d/kick.fail"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  rm -f "$d/kick.fail"
  rc_cnt=$(wc -l < "$d/hy2.restarts" | tr -d ' ')
  t "hy2: failed kick restarts service" "2" "$rc_cnt"

  # 6) Changed hy.yaml restarts
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" PORT=8443 SNI=example.com API=10085 TLS_PORT=18443 HY_PORT=18449 HY_MASQ=https://example.com sh "$d/apply.sh" >/dev/null 2>&1
  rc_cnt=$(wc -l < "$d/hy2.restarts" | tr -d ' ')
  t "hy2: changed hy.yaml restarts service" "3" "$rc_cnt"

  # 7) Changed hy.crt or hysteria binary restarts; failed restart is retried on next run
  printf 'cert-v2\n' > "$d/hy.crt"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  t "hy2: changed hy.crt restarts service" "4" "$(wc -l < "$d/hy2.restarts" | tr -d ' ')"
  printf '#!/bin/sh\n# v2\nexit 0\n' > "$d/bin/hysteria"
  chmod +x "$d/bin/hysteria"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  t "hy2: changed hysteria binary restarts service" "5" "$(wc -l < "$d/hy2.restarts" | tr -d ' ')"
  printf 'key-v2\n' > "$d/hy.key"
  : > "$d/restart.fail"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  rm -f "$d/restart.fail"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  t "hy2: failed restart is retried on next run" "7" "$(wc -l < "$d/hy2.restarts" | tr -d ' ')"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  t "hy2: steady state after retry does not restart again" "7" "$(wc -l < "$d/hy2.restarts" | tr -d ' ')"

  # 8) No enabled devices stops hy2
  : > "$d/devices.txt"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  t "hy2: no enabled device stops service" "1 no" "$(wc -l < "$d/hy2.stops" | tr -d ' ') $([ -f "$d/hy2.active" ] && echo yes || echo no)"

  # 9) hy_collect.sh adds tx+rx bytes to usage.txt and never corrupts usage.txt on API failure
  printf 'alice|1000|1700000000\nbob|500|1700000000\n' > "$d/usage.txt"
  printf '{"alice":{"tx":514,"rx":4017},"carol":{"tx":100,"rx":200}}\n' > "$d/traffic.json"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/hy_collect.sh"
  t "hy_collect: queries /traffic?clear=1 with secret" "GET|$sec|http://127.0.0.1:10086/traffic?clear=1" "$(tail -n 1 "$d/traffic.log")"
  t "hy_collect: adds tx+rx to existing user" "5531" "$(awk -F'|' '$1=="alice"{print $2}' "$d/usage.txt")"
  t "hy_collect: preserves untouched user line" "bob|500|1700000000" "$(awk -F'|' '$1=="bob"{print $0}' "$d/usage.txt")"
  t "hy_collect: adds new user bytes" "300" "$(awk -F'|' '$1=="carol"{print $2}' "$d/usage.txt")"
  u_snap=$(cat "$d/usage.txt")
  : > "$d/traffic.fail"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/hy_collect.sh"
  rm -f "$d/traffic.fail"
  t "hy_collect: failed API call keeps usage.txt intact" "$u_snap" "$(cat "$d/usage.txt")"
  printf 'not json\n' > "$d/traffic.json"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/hy_collect.sh"
  t "hy_collect: invalid JSON keeps usage.txt intact" "$u_snap" "$(cat "$d/usage.txt")"
  t "check script collects hysteria2 bytes" "yes" "$(vpn_guest_check_script | grep -q 'sh hy_collect.sh' && echo yes || echo no)"

  # 10) End-to-end check.sh with exact 1 GB Hysteria2 usage: exact integer kept (no %.6g truncation),
  #     device switched off and kicked without restart, counters preserved across cert restart, and self-heal retry.
  vpn_guest_check_script | sed \
    -e "s#/etc/vpsforge-vpn#$d#g" \
    -e "s#/usr/local/bin/xray#$d/bin/xray#g" \
    -e "s#/usr/local/bin/hysteria#$d/bin/hysteria#g" \
    > "$d/check.sh"
  printf 'alice|uuid-a|reality|0|0|1|0|on\nbob|uuid-b|reality|0|0|0|0|on\n' > "$d/devices.txt"
  printf '{}' > "$d/traffic.json"
  : > "$d/usage.txt"
  : > "$d/hy2.restarts"
  : > "$d/kick.log"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" PORT=8443 SNI=example.com API=10085 TLS_PORT=18443 HY_PORT=18449 HY_MASQ=https://example.com sh "$d/apply.sh" >/dev/null 2>&1
  printf '{"alice":{"tx":500000000,"rx":573741824}}\n' > "$d/traffic.json"
  out=$(PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/check.sh" 2>&1)
  t "hy2 limit: exact 1 GB usage kept as integer (no scientific notation)" "1073741824" "$(awk -F'|' '$1=="alice"{print $2}' "$d/usage.txt")"
  t "hy2 limit: check.sh marks alice off-data and keeps bob on" "off-data on" \
    "$(awk -F'|' '$1=="alice"{print $8}' "$d/devices.txt") $(awk -F'|' '$1=="bob"{print $8}' "$d/devices.txt")"
  t "hy2 limit: alice kicked without restarting hy2" "1 POST|$sec|[\"alice\"]|http://127.0.0.1:10086/kick" \
    "$(wc -l < "$d/hy2.restarts" | tr -d ' ') $(tail -n 1 "$d/kick.log")"
  printf '{"bob":{"tx":10000,"rx":20000}}\n' > "$d/traffic.json"
  printf 'cert-v3\n' > "$d/hy.crt"
  PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/apply.sh" >/dev/null 2>&1
  t "hy2 restart: counters saved before restart and not double-counted" "2 30000" \
    "$(wc -l < "$d/hy2.restarts" | tr -d ' ') $(awk -F'|' '$1=="bob"{print $2}' "$d/usage.txt")"
  rm -f "$d/hy.sig"
  out=$(PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/check.sh" 2>&1)
  t "hy2 self-heal: missing hy.sig retried by check.sh" "3 yes" \
    "$(wc -l < "$d/hy2.restarts" | tr -d ' ') $([ -f "$d/hy.sig" ] && echo yes || echo no)"
  t "hy2 self-heal: says it was applied again" 1 "$(grep -c '^HEAL hy2 was unapplied, applied again' <<< "$out")"
  rm -f "$d/hy.sig"; : > "$d/restart.fail"
  out=$(PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/check.sh" 2>&1)
  t "hy2 self-heal: a failure is not called applied" "1 0" \
    "$(grep -c '^HEAL hy2 apply failed again' <<< "$out") $(grep -c 'applied again$' <<< "$out")"

  # an apply.sh from before hy.sig restarts Hysteria2 on every run and never writes hy.sig: the check must not call it
  rm -f "$d/hy.sig" "$d/restart.fail"
  printf '#!/bin/sh\necho ran >> "%s/old.ran"\n' "$d" > "$d/apply.sh"
  out=$(PATH="$d/bin:$PATH" HY_TEST_DIR="$d" sh "$d/check.sh" 2>&1)
  t "hy2 self-heal: an old apply.sh is left alone" "no 0" "$([ -f "$d/old.ran" ] && echo yes || echo no) $(grep -c 'HEAL hy2' <<< "$out")"

  rm -rf "$d"
}
