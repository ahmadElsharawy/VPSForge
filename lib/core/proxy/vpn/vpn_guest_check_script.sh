#!/bin/bash
# Print the script that lives inside the VPS (/etc/vpsforge-vpn/check.sh).
# It reads (and resets) Xray's per-device traffic counters and adds them to usage.txt
# (name|total_bytes|last_active_epoch). Without "collect" it also switches off devices that
# passed their data limit or whose days are over, prints one line per device switched off,
# and applies the new config.
vpn_guest_check_script() {
  cat <<'EOF_CHECK'
#!/bin/sh
D=/etc/vpsforge-vpn
cd "$D" || exit 0
# An update is replacing the scripts and programs (vpn_guest_scripts_refresh) and applies them itself: the next check does
# the rest. One that was cut short stops counting after 15 minutes.
if [ "${1:-}" != collect ] && [ -n "$(find updating -mmin -15 2>/dev/null)" ]; then exit 0; fi
# Self-heal (every 5 minutes, from the host cron): a WireGuard / AmneziaWG interface that is gone or DOWN (a failed apply, e.g. its UDP
# port still busy; the host reloading the module) is brought back by its own apply script. Not for "collect", which apply.sh itself calls.
if [ "${1:-}" != collect ]; then
  for _p in wg awg; do
    case "$_p" in wg) _port="${WG_PORT:-}" ;; *) _port="${AWG_PORT:-}" ;; esac
    [ -n "$_port" ] && [ -f "$D/${_p}_apply.sh" ] || continue
    ip -o link show "${_p}0" 2>/dev/null | grep -q '[<,]UP[,>]' && continue
    if sh "$D/${_p}_apply.sh" >/dev/null 2>&1; then echo "HEAL ${_p}0 was down, applied again"; else echo "HEAL ${_p}0 is down and applying it again failed"; fi
  done
  # Retry Hysteria2 if an earlier kick/restart failed (apply.sh removes hy.sig on failure). An apply.sh from before hy.sig (an update that
  # could not replace it) never writes it and restarts Hysteria2 on every run: it would cut its users every 5 minutes, so it is left alone.
  if [ -s "$D/hy_users.txt" ] && [ ! -f "$D/hy.sig" ] && [ -x /usr/local/bin/hysteria ] && grep -qs 'hy\.sig' "$D/apply.sh"; then
    # apply.sh ends well even when only Hysteria2 failed (Xray runs): hy.sig tells
    sh "$D/apply.sh" >/dev/null 2>&1 || true
    if [ -f "$D/hy.sig" ]; then echo "HEAL hy2 was unapplied, applied again"; else echo "HEAL hy2 apply failed again"; fi
  fi
fi
[ -s devices.txt ] || exit 0
# One writer of usage.txt and devices.txt at a time: the 5-minute check, the menu ("collect") and a change of the devices can meet,
# and the counters are read once only (they go back to zero), so what a lost write held was never counted. Given back
# before apply.sh, which counts too.
exec 7>usage.lock
if command -v flock >/dev/null 2>&1; then flock -w 60 7 || true; fi
export VPN_USAGE_LOCKED=1   # sb_collect.sh takes the lock itself when something else runs it
touch usage.txt
# WireGuard, AmneziaWG, sing-box and Hysteria2 bytes go into usage.txt first (no-ops on a VPN without them)
[ -f wg_collect.sh ] && sh wg_collect.sh >/dev/null 2>&1 || true
[ -f awg_collect.sh ] && sh awg_collect.sh >/dev/null 2>&1 || true
[ -f sb_collect.sh ] && sh sb_collect.sh >/dev/null 2>&1 || true
[ -f hy_collect.sh ] && sh hy_collect.sh >/dev/null 2>&1 || true
now=$(date +%s)
/usr/local/bin/xray api statsquery --server="127.0.0.1:${API:-10085}" -pattern "user>>>" -reset 2>/dev/null > .stats || : > .stats
# lines look like:  "name": "user>>>phone>>>traffic>>>downlink",   then   "value": "12345"
awk -v now="$now" -v st=.stats -v newus=usage.txt.new '
  BEGIN {
    while ((getline line < st) > 0) {
      if (line ~ /"name"/) { n = line; sub(/.*user>>>/, "", n); sub(/>>>.*/, "", n) }
      else if (line ~ /"value"/ && n != "") { v = line; gsub(/[^0-9]/, "", v); got[n] += v; n = "" }
    }
  }
  { split($0, u, "|"); total[u[1]] = u[2] + 0; active[u[1]] = u[3]; order[++k] = u[1] }
  END {
    for (i = 1; i <= k; i++) {
      m = order[i]; seen[m] = 1
      a = (got[m] > 0) ? now : active[m]
      printf "%s|%.0f|%s\n", m, total[m] + got[m], a > newus
    }
    for (m in got) if (!(m in seen)) printf "%s|%.0f|%s\n", m, got[m], now > newus
    close(newus)
  }
' usage.txt
if [ -f usage.txt.new ]; then mv -f usage.txt.new usage.txt; fi
rm -f .stats
[ "${1:-}" = "collect" ] && exit 0
awk -F'|' -v now="$now" -v us=usage.txt -v newdev=devices.txt.new '
  BEGIN { while ((getline l < us) > 0) { split(l, u, "|"); used[u[1]] = u[2] + 0 } }
  NF >= 2 {
    limit = ($6 == "" ? 0 : $6); ex = ($7 == "" ? 0 : $7); state = ($8 == "" ? "on" : $8)
    if (state == "on" && limit > 0 && used[$1] >= limit * 1073741824) { state = "off-data"; print "OFF " $1 " data" }
    if (state == "on" && ex > 0 && now >= ex) { state = "off-time"; print "OFF " $1 " time" }
    print $1 "|" $2 "|" $3 "|" $4 "|" $5 "|" limit "|" ex "|" state > newdev
  }
' devices.txt > .events
mv -f devices.txt.new devices.txt
events=$(cat .events)
rm -f .events
exec 7>&-
unset VPN_USAGE_LOCKED
[ -n "$events" ] || exit 0
printf '%s\n' "$events"
# if the switch-off could not be applied, those devices are "on" again so the next check tries again (otherwise they
# would stay marked "off" but keep working with no limit). Only they: another device may have been changed since.
if ! sh "$D/apply.sh"; then
  exec 7>usage.lock
  if command -v flock >/dev/null 2>&1; then flock -w 60 7 || true; fi
  printf '%s\n' "$events" | awk -F'|' -v OFS='|' '
    NR == FNR { split($0, e, " "); back[e[2]] = 1; next }
    ($1 in back) && $8 ~ /^off-/ { $8 = "on" }
    { print }
  ' - devices.txt > devices.txt.new && mv -f devices.txt.new devices.txt
fi
EOF_CHECK
}
