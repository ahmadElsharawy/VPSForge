#!/bin/bash
# Print the AmneziaWG traffic counter script that lives inside the VPS (/etc/vpsforge-vpn/awg_collect.sh).
#   vpn_guest_awg_collect_script
vpn_guest_awg_collect_script() {
  cat <<'EOF_AWGC'
#!/bin/sh
PATH="/usr/local/bin:$PATH"
D=/etc/vpsforge-vpn
cd "$D" || exit 0
[ -s awg_peers.txt ] || exit 0
ip link show awg0 >/dev/null 2>&1 || exit 0
touch usage.txt awg_last.txt
now=$(date +%s)
awg show awg0 transfer > .awgt 2>/dev/null || : > .awgt
awk -F'|' -v now="$now" '
  FILENAME == "awg_peers.txt" { name[$3] = $1; next }
  FILENAME == "awg_last.txt"  { last[$1] = $2; next }
  FILENAME == ".awgt" {
    n = split($0, t, /[ \t]+/)
    if (n < 3 || !(t[1] in name)) next
    tot = t[2] + t[3]
    prev = last[t[1]] + 0
    d = (tot >= prev) ? tot - prev : tot
    add[name[t[1]]] += d
    seen[t[1]] = tot
    next
  }
  FILENAME == "usage.txt" { split($0, u, "|"); k++; order[k] = u[1]; total[u[1]] = u[2]; active[u[1]] = u[3]; next }
  END {
    for (p in seen) print p "|" seen[p] > "awg_last.new"
    close("awg_last.new")
    for (i = 1; i <= k; i++) {
      m = order[i]
      a = (add[m] > 0) ? now : active[m]
      print m "|" (total[m] + add[m]) "|" a > "usage.txt.new"
    }
    for (m in add) if (!(m in total) && add[m] > 0) print m "|" add[m] "|" now > "usage.txt.new"
    close("usage.txt.new")
  }
' awg_peers.txt awg_last.txt .awgt usage.txt
[ -f awg_last.new ] && mv -f awg_last.new awg_last.txt
[ -f usage.txt.new ] && mv -f usage.txt.new usage.txt
rm -f .awgt
exit 0
EOF_AWGC
}
