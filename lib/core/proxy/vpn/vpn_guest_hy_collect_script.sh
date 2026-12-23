#!/bin/bash
# Print the Hysteria2 traffic counter script that lives inside the VPS (/etc/vpsforge-vpn/hy_collect.sh).
# It reads (and clears) Hysteria2's per-user traffic counters from the local Traffic Stats API
# (GET /traffic?clear=1) and adds tx+rx bytes to usage.txt (name|total_bytes|last_active_epoch).
#   vpn_guest_hy_collect_script
vpn_guest_hy_collect_script() {
  cat <<'EOF_HYC'
#!/bin/sh
D=/etc/vpsforge-vpn
cd "$D" || exit 0
umask 077
_hy_api="${HY_API:-}"
[ -f apply.env ] && . ./apply.env
HY_API="${_hy_api:-${HY_API:-10086}}"
[ -s hy_api.secret ] || exit 0
command -v curl >/dev/null 2>&1 || exit 0
hy_secret=$(cat hy_api.secret 2>/dev/null) || exit 0
[ -n "$hy_secret" ] || exit 0
rm -f .hyc.json usage.txt.new
if ! curl -fsS --max-time 5 -H "Authorization: $hy_secret" "http://127.0.0.1:$HY_API/traffic?clear=1" > .hyc.json 2>/dev/null; then
  rm -f .hyc.json
  exit 0
fi
[ -s .hyc.json ] || { rm -f .hyc.json; exit 0; }
touch usage.txt
now=$(date +%s)
awk -v now="$now" '
  BEGIN {
    bad = 0; has_add = 0; k = 0; s = ""
    while ((getline line < ".hyc.json") > 0) s = s " " line
    close(".hyc.json")
    gsub(/^[ \t\r\n]+|[ \t\r\n]+$/, "", s)
    if (substr(s, 1, 1) != "{" || substr(s, length(s), 1) != "}") { bad = 1; exit 1 }
    body = substr(s, 2, length(s) - 2)
    while (match(body, /"[^"]+"[ \t\r\n]*:[ \t\r\n]*[{][^}]*[}]/)) {
      ent = substr(body, RSTART, RLENGTH)
      body = substr(body, RSTART + RLENGTH)
      match(ent, /"[^"]+"/)
      name = substr(ent, RSTART + 1, RLENGTH - 2)
      match(ent, /[{][^}]*[}]/)
      inner = substr(ent, RSTART + 1, RLENGTH - 2)
      tx = 0; rx = 0
      if (match(inner, /"tx"[ \t\r\n]*:[ \t\r\n]*[0-9]+/)) {
        t = substr(inner, RSTART, RLENGTH)
        sub(/.*:[ \t\r\n]*/, "", t)
        tx = t + 0
      }
      if (match(inner, /"rx"[ \t\r\n]*:[ \t\r\n]*[0-9]+/)) {
        r = substr(inner, RSTART, RLENGTH)
        sub(/.*:[ \t\r\n]*/, "", r)
        rx = r + 0
      }
      if (name != "" && name !~ /[|]/ && tx + rx > 0) {
        add[name] += tx + rx
        has_add = 1
      }
    }
    if (!has_add) exit 0
  }
  {
    split($0, u, "|")
    if (u[1] == "") next
    k++
    order[k] = u[1]
    total[u[1]] = u[2] + 0
    active[u[1]] = u[3]
  }
  END {
    if (bad || !has_add) exit bad
    for (i = 1; i <= k; i++) {
      m = order[i]
      seen[m] = 1
      a = (add[m] > 0) ? now : active[m]
      printf "%s|%.0f|%s\n", m, total[m] + add[m], a > "usage.txt.new"
    }
    for (m in add) {
      if (!(m in seen) && add[m] > 0) {
        printf "%s|%.0f|%s\n", m, add[m], now > "usage.txt.new"
      }
    }
    close("usage.txt.new")
  }
' usage.txt && [ -f usage.txt.new ] && mv -f usage.txt.new usage.txt
rm -f .hyc.json usage.txt.new
exit 0
EOF_HYC
}
