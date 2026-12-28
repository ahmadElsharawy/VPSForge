#!/bin/bash
# Offline tests for sing-box user changes: adding, removing, switching off and renewing a device without a restart,
# the spare pool, the block rules, the cases that must restart, a reboot, and a VPN made by an older version.
sb_hot_case() {
  local d tab_slot lap_uuid lap_mark tab_uuid d3_uuid
  d=$(mktemp -d)
  sb_hot_stubs "$d"
  vpn_guest_sb_script | sed -e '/^PATH=/d' -e "s#/etc/vpsforge-vpn#$d#g" -e "s#/etc/systemd/system#$d/systemd#g" \
    -e "s#/run/systemd/system#$d/run-systemd#g" -e "s#/usr/local/bin/sing-box#$d/bin/sing-box#g" \
    -e "s#/proc/\[0-9\]#$d/proc/[0-9]#" > "$d/sb_apply.sh"
  vpn_guest_sb_collect_script | sed -e '/^PATH=/d' -e "s#/etc/vpsforge-vpn#$d#g" > "$d/sb_collect.sh"
  printf "SB_PORT='18445'\nSBTLS_PORT='18446'\nSNI='example.com'\n" > "$d/apply.env"
  printf 'server-key\n' > "$d/server.key"; printf '0123456789abcdef\n' > "$d/short.id"
  printf 'cert-v1\n' > "$d/tls.crt"; printf 'key-v1\n' > "$d/tls.key"
  : > "$d/restarts"

  sb_hot_host "$d" vpn_add_device v phone 0 0 >/dev/null
  t "sb: the first device starts sing-box" "1 ok" "$(wc -l < "$d/restarts" | tr -d ' ') $(sb_hot_state "$d")"
  t "sb: a pool of spare identities is loaded with it" "3" "$(wc -l < "$d/sb_spares.txt" | tr -d ' ')"
  t "sb: the unit tells sb_rules.sh that sing-box starts" 1 "$(grep -c 'sb_rules.sh start$' "$d/systemd/vpsforge-singbox.service")"
  t "sb: plain TLS stays out while Xray has it" 0 "$(grep -c sb-plain "$d/running.json")"
  t "sb: sb.json is valid JSON" ok "$(python3 -c 'import json,sys; json.load(open(sys.argv[1])); print("ok")' "$d/running.json" | tr -d '\r')"

  sb_hot_host "$d" vpn_add_device v laptop 0 0 >/dev/null
  lap_uuid=$(awk -F'|' '$1 == "laptop" { print $2 }' "$d/devices.txt")
  lap_mark=$(awk -F'|' '$2 == "laptop" { print $1 }' "$d/sb_marks.txt")
  t "sb: a new device takes a spare and nothing restarts" "spare-1 1 ok" "$lap_uuid $(wc -l < "$d/restarts" | tr -d ' ') $(sb_hot_state "$d")"
  echo 5000 > "$d/bytes.$lap_mark"
  sb_hot_host "$d" vpn_guest_apply v
  rm -f "$d/bytes.$lap_mark"
  t "sb: traffic of the new device's mark is counted for it" "5000" "$(awk -F'|' '$1 == "laptop" { print $2 }' "$d/usage.txt")"
  echo 1073736824 > "$d/bytes.$lap_mark"
  sb_hot_host "$d" vpn_guest_apply v
  rm -f "$d/bytes.$lap_mark"
  t "sb: 1 GB traffic stays exact integer (no scientific notation)" "1073741824" "$(awk -F'|' '$1 == "laptop" { print $2 }' "$d/usage.txt")"

  sb_hot_host "$d" vpn_remove_device v laptop >/dev/null
  t "sb: removing a device restarts nothing and blocks it" "1 ok" "$(wc -l < "$d/restarts" | tr -d ' ') $(sb_hot_state "$d")"
  t "sb: the removed device is out of sb.json at once" 0 "$(grep -c "\"$lap_uuid\"" "$d/sb.json")"

  sb_hot_host "$d" vpn_add_device v tablet 0 0 >/dev/null
  tab_uuid=$(awk -F'|' '$1 == "tablet" { print $2 }' "$d/devices.txt")
  tab_slot=$(awk -F'|' -v id="$tab_uuid" '$2 == id { print $1 }' "$d/sb.users")
  t "sb: the next device never gets the removed device's identity or slot" "yes ok" \
    "$([ "$tab_uuid" != "$lap_uuid" ] && [ "$((7700000 + tab_slot))" != "$lap_mark" ] && echo yes) $(sb_hot_state "$d")"

  sed 's/^\(tablet|.*\)|on$/\1|off-data/' "$d/devices.txt" > "$d/devices.new" && mv -f "$d/devices.new" "$d/devices.txt"
  sb_hot_host "$d" vpn_guest_apply v
  t "sb: switching a device off restarts nothing and blocks it" "1 ok" "$(wc -l < "$d/restarts" | tr -d ' ') $(sb_hot_state "$d")"
  sb_hot_host "$d" vpn_set_device_limits v tablet 0 0 >/dev/null
  t "sb: renewing it unblocks it without a restart" "1 ok" "$(wc -l < "$d/restarts" | tr -d ' ') $(sb_hot_state "$d")"

  sb_hot_host "$d" vpn_add_device v d3 0 0 >/dev/null
  t "sb: the last spare still needs no restart" "1 ok" "$(wc -l < "$d/restarts" | tr -d ' ') $(sb_hot_state "$d")"
  sb_hot_host "$d" vpn_add_device v d4 0 0 >/dev/null
  t "sb: an empty pool costs one restart, which refills it" "2 3 ok" \
    "$(wc -l < "$d/restarts" | tr -d ' ') $(wc -l < "$d/sb_spares.txt" | tr -d ' ') $(sb_hot_state "$d")"
  t "sb: a start leaves no old block rules" 0 "$(cat "$d/ipt/iptables/filter/VPSF_SBB" | wc -l | tr -d ' ')"

  : > "$d/noblock"
  sb_hot_host "$d" vpn_remove_device v d4 >/dev/null
  rm -f "$d/noblock"
  t "sb: a block that cannot be installed restarts sing-box instead" "3 ok" "$(wc -l < "$d/restarts" | tr -d ' ') $(sb_hot_state "$d")"

  printf 'cert-v2\n' > "$d/tls.crt"
  sb_hot_host "$d" vpn_guest_apply v
  t "sb: a new certificate restarts" 4 "$(wc -l < "$d/restarts" | tr -d ' ')"
  printf '# new build\n' >> "$d/bin/sing-box"
  : > "$d/restart.fail"
  sb_hot_host "$d" vpn_guest_apply v
  rm -f "$d/restart.fail"
  sb_hot_host "$d" vpn_guest_apply v
  sb_hot_host "$d" vpn_guest_apply v
  t "sb: a new program restarts, a failed restart is retried once, then it is quiet" "6 ok" \
    "$(wc -l < "$d/restarts" | tr -d ' ') $(sb_hot_state "$d")"

  d3_uuid=$(awk -F'|' '$1 == "d3" { print $2 }' "$d/devices.txt")
  sb_hot_host "$d" vpn_remove_device v d3 >/dev/null
  rm -rf "$d/ipt" "$d/proc/1" "$d/running.json"   # a reboot: rules and process are gone, the unit starts sing-box again
  PATH="$d/bin:$PATH" T="$d" sh "$d/bin/systemctl" restart vpsforge-singbox
  t "sb: after a reboot the removed device is not loaded" "0 ok" "$(grep -c "\"$d3_uuid\"" "$d/running.json") $(sb_hot_state "$d")"

  : > "$d/check.fail"
  sb_hot_host "$d" vpn_remove_device v tablet >/dev/null
  t "sb: a config that fails its check keeps sing-box running with the removed device blocked" "yes ok" \
    "$([ -f "$d/running.json" ] && echo yes) $(sb_hot_state "$d")"
  rm -rf "$d/ipt" "$d/proc/1" "$d/running.json"
  PATH="$d/bin:$PATH" T="$d" sh "$d/bin/systemctl" restart vpsforge-singbox
  t "sb: and still blocked when the old config is loaded again after a reboot" ok "$(sb_hot_state "$d")"
  : > "$d/noblock"
  rm -rf "$d/ipt"   # no rules left and none can be added
  sb_hot_host "$d" vpn_guest_apply v
  t "sb: neither a block nor a clean config: sing-box is stopped" "no" "$([ -f "$d/running.json" ] && echo yes || echo no)"
  rm -f "$d/noblock" "$d/check.fail"
  sb_hot_host "$d" vpn_guest_apply v
  t "sb: the next good run starts it again" ok "$(sb_hot_state "$d")"

  sb_hot_host "$d" vpn_remove_device v phone >/dev/null
  t "sb: no device left: sing-box is stopped" "no" "$([ -f "$d/running.json" ] && echo yes || echo no)"
  t "sb: and sb.json holds spares only" "$(grep -c . "$d/sb_spares.txt")" \
    "$(grep -o '"uuid":"[^"]*"' "$d/sb.json" | sort -u | wc -l | tr -d ' ')"

  # a VPN made before this: users named by device, a unit without "start", none of the new files
  printf 'old1|id-old-1|full|||0|0|on\n' > "$d/devices.txt"
  rm -rf "$d/sb.users" "$d/sb.loaded" "$d/sb.loaded.sig" "$d/sb.sig" "$d/sb_spares.txt" "$d/sb_next" "$d/ipt"
  printf 'ExecStartPre=-/bin/sh %s/sb_rules.sh\n' "$d" > "$d/systemd/vpsforge-singbox.service"
  mkdir -p "$d/proc/1"; echo sing-box > "$d/proc/1/comm"; echo '{"old":1}' > "$d/running.json"
  : > "$d/restarts"
  sb_hot_host "$d" vpn_guest_apply v
  t "sb: an older VPN restarts once and gets the new unit" "1 1 ok" \
    "$(wc -l < "$d/restarts" | tr -d ' ') $(grep -c 'sb_rules.sh start$' "$d/systemd/vpsforge-singbox.service") $(sb_hot_state "$d")"
  sb_hot_host "$d" vpn_add_device v new1 0 0 >/dev/null
  t "sb: after that, adding a device restarts nothing" "1 ok" "$(wc -l < "$d/restarts" | tr -d ' ') $(sb_hot_state "$d")"


  # plain TLS moved here from Xray (tls_by): the same users, without a flow, on TLS_PORT
  echo "TLS_PORT='18443'" >> "$d/apply.env"; echo sb > "$d/tls_by"
  sb_hot_host "$d" vpn_guest_apply v
  t "sb: plain TLS gets every user, without a flow" ok "$(python3 -c '
import json, sys
b = {x["tag"]: x for x in json.load(open(sys.argv[1]))["inbounds"]}
p = b["sb-plain"]
same = [(u["name"], u["uuid"]) for u in p["users"]] == [(u["name"], u["uuid"]) for u in b["sb-tls"]["users"]]
print("ok" if same and p["listen_port"] == 18443 and not any("flow" in u for u in p["users"]) else "bad")' "$d/running.json" | tr -d '\r')"
  rm -rf "$d"
}
