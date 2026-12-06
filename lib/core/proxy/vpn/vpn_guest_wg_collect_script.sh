#!/bin/bash
# Print the WireGuard traffic counter script that lives inside the VPS (/etc/vpsforge-vpn/wg_collect.sh).
# It reads each peer's byte counters (kernel, since the interface came up) and adds the new bytes
# to usage.txt, the same file the Xray counters go to. wg_last.txt keeps the last reading per key.
vpn_guest_wg_collect_script() {
  cat <<'EOF_WGC'
#!/bin/sh
D=/etc/vpsforge-vpn
cd "$D" || exit 0
[ -s wg_peers.txt ] || exit 0
ip link show wg0 >/dev/null 2>&1 || exit 0
touch usage.txt wg_last.txt
now=$(date +%s)
wg show wg0 transfer > .wgt 2>/dev/null || : > .wgt
awk -F'|' -v now="$now" '
  FILENAME == "wg_peers.txt" { name[$3] = $1; next }
  FILENAME == "wg_last.txt"  { last[$1] = $2; next }
  FILENAME == ".wgt" {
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
    for (p in seen) print p "|" seen[p] > "wg_last.new"
    close("wg_last.new")
    for (i = 1; i <= k; i++) {
      m = order[i]
      a = (add[m] > 0) ? now : active[m]
      print m "|" (total[m] + add[m]) "|" a > "usage.txt.new"
    }
    for (m in add) if (!(m in total) && add[m] > 0) print m "|" add[m] "|" now > "usage.txt.new"
    close("usage.txt.new")
  }
' wg_peers.txt wg_last.txt .wgt usage.txt
[ -f wg_last.new ] && mv -f wg_last.new wg_last.txt
[ -f usage.txt.new ] && mv -f usage.txt.new usage.txt
rm -f .wgt
exit 0
EOF_WGC
}
