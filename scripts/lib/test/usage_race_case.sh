#!/bin/bash
# Offline test: several usage checks at the same time (5-minute check, the menu's list, a config change) lose no byte, a device added
# while a check runs keeps its line, and a switch-off that could not be applied gives back only its own device.
usage_race_case() {
  local d i
  d=$(mktemp -d); mkdir -p "$d/bin" "$d/counter"
  vpn_guest_check_script | sed -e "s#/etc/vpsforge-vpn#$d#g" -e "s#/usr/local/bin/xray#$d/bin/xray#g" > "$d/check.sh"
  # the counter is read and goes back to zero, like Xray's; the answer takes a moment
  cat > "$d/bin/xray" <<E_X
#!/bin/sh
case "\$2" in statsquery)
  n=0; for f in "$d"/counter/*; do rm "\$f" 2>/dev/null && n=\$((n + 1000)); done
  sleep 0.\$((\$\$ % 3))
  printf ' "name": "user>>>phone>>>traffic>>>downlink",\n "value": "%s"\n' "\$n" ;;
uuid) echo id-new ;;
esac
E_X
  chmod +x "$d/bin/xray"
  printf 'phone|id1|full|||0|0|on\n' > "$d/devices.txt"; printf 'phone|0|0\n' > "$d/usage.txt"
  for i in 1 2 3 4 5 6 7 8 9 10 11 12; do
    : > "$d/counter/$i"
    sh "$d/check.sh" collect & 
    sleep 0.05
  done > /dev/null 2>&1
  wait
  t "usage: 12 checks at the same time count every byte" "12000" "$(awk -F'|' '$1 == "phone" { print $2 }' "$d/usage.txt")"
  # a device added while the check is waiting for the counters
  (
    is_vps_running() { return 0; }; vpn_guest_apply() { return 0; }; vpn_get_port() { echo 51990; }; VPN_GUEST_DIR="$d"
    incus() { shift 2; local e=(); while [ $# -gt 0 ] && [ "$1" != -- ]; do [ "$1" = --env ] && shift; e+=("$1"); shift; done; shift; env "${e[@]}" sh -c "$(printf '%s' "$3" | sed "s#/usr/local/bin/xray#$d/bin/xray#g")"; }
    sed -i 's/sleep 0.*/sleep 1/' "$d/bin/xray"
    sh "$d/check.sh" & sleep 0.4
    vpn_add_device v1 tablet 5 0
    wait
  ) > /dev/null 2>&1
  t "usage: a device added during a check keeps its usage line" "phone tablet" "$(cut -d'|' -f1 "$d/usage.txt" | tr '\n' ' ' | sed 's/ $//')"
  # phone is over its limit, apply fails, and meanwhile "tablet" is renewed
  printf 'phone|id1|full|||1|0|on\ntablet|id2|full|||5|0|on\n' > "$d/devices.txt"
  printf 'phone|2000000000|1\ntablet|0|0\n' > "$d/usage.txt"
  printf '#!/bin/sh\nsed "s/^tablet|id2|full|||5|/tablet|id2|full|||9|/" "%s/devices.txt" > "%s/x" && mv "%s/x" "%s/devices.txt"\nexit 1\n' "$d" "$d" "$d" "$d" > "$d/apply.sh"
  sh "$d/check.sh" > "$d/out" 2>&1
  t "usage: a failed switch-off is tried again, and a change made meanwhile stays" "OFF phone data phone|1|on tablet|9|on" \
    "$( (cat "$d/out"; awk -F"|" "{ print \$1 \"|\" \$6 \"|\" \$8 }" "$d/devices.txt") | tr "\n" " " | sed "s/ \$//")"
  rm -rf "$d"
}
