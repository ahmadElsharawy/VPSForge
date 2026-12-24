#!/bin/bash
# Print the sing-box traffic counter script that lives inside the VPS (/etc/vpsforge-vpn/sb_collect.sh).
# It reads (and zeroes) the iptables counters of chain VPSF_SB (one rule per device mark, in the order of
# sb_marks.txt) and adds the bytes to usage.txt (name|total_bytes|last_active_epoch).
#   vpn_guest_sb_collect_script
vpn_guest_sb_collect_script() {
  cat <<'EOF_SBC'
#!/bin/sh
PATH="/usr/local/bin:$PATH"
D=/etc/vpsforge-vpn
cd "$D" || exit 0
[ -s sb_marks.txt ] || exit 0
# the same lock as check.sh (which holds it when it runs this): one writer of usage.txt at a time
if [ -z "${VPN_USAGE_LOCKED:-}" ]; then
  exec 7>usage.lock
  if command -v flock >/dev/null 2>&1; then flock -w 60 7 || true; fi
fi
touch usage.txt
now=$(date +%s)
# bytes of every rule in order, IPv4 then IPv6 (-Z zeroes what was read)
rm -f .sbc.v4 .sbc.v6
iptables -t mangle -L VPSF_SB -nvxZ 2>/dev/null | awk 'NR > 2 { print $2 }' > .sbc.v4 || : > .sbc.v4
if command -v ip6tables >/dev/null 2>&1; then
  ip6tables -t mangle -L VPSF_SB -nvxZ 2>/dev/null | awk 'NR > 2 { print $2 }' > .sbc.v6 || : > .sbc.v6
else
  : > .sbc.v6
fi
touch .sbc.v4 .sbc.v6
awk -F'|' -v now="$now" '
  FILENAME == "sb_marks.txt" { k++; name[k] = $2; next }
  FILENAME == ".sbc.v4" || FILENAME == ".sbc.v6" { if ($1 + 0 > 0 && FNR <= k) add[name[FNR]] += $1; next }
  FILENAME == "usage.txt" { j++; order[j] = $1; total[$1] = $2 + 0; active[$1] = $3; next }
  END {
    for (i = 1; i <= j; i++) {
      m = order[i]
      a = (add[m] > 0) ? now : active[m]
      printf "%s|%.0f|%s\n", m, total[m] + add[m], a > "usage.txt.new"
    }
    for (m in add) if (!(m in total) && add[m] > 0) printf "%s|%.0f|%s\n", m, add[m], now > "usage.txt.new"
    close("usage.txt.new")
  }
' sb_marks.txt .sbc.v4 .sbc.v6 usage.txt
[ -f usage.txt.new ] && mv -f usage.txt.new usage.txt
rm -f .sbc.v4 .sbc.v6
exit 0
EOF_SBC
}
