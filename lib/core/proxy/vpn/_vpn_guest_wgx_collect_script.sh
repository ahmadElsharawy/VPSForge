#!/bin/bash
# Print the traffic counter script that lives inside the VPS for WireGuard (wg) or AmneziaWG (awg),
# /etc/vpsforge-vpn/<kind>_collect.sh. It reads each peer's byte counters (kernel, since the interface
# came up) and adds the new bytes to usage.txt, the same file the Xray counters go to.
# <kind>_last.txt keeps the last reading per key.
#   _vpn_guest_wgx_collect_script <wg|awg>
_vpn_guest_wgx_collect_script() {
  local kind="${1:?wg or awg}"
  sed "s/@K@/$kind/g" <<'EOF_WGXC'
#!/bin/sh
PATH="/usr/local/bin:$PATH"
D=/etc/vpsforge-vpn
cd "$D" || exit 0
[ -s @K@_peers.txt ] || exit 0
ip link show @K@0 >/dev/null 2>&1 || exit 0
touch usage.txt @K@_last.txt
now=$(date +%s)
@K@ show @K@0 transfer > .@K@t 2>/dev/null || : > .@K@t
awk -F'|' -v now="$now" '
  FILENAME == "@K@_peers.txt" { name[$3] = $1; next }
  FILENAME == "@K@_last.txt"  { last[$1] = $2; next }
  FILENAME == ".@K@t" {
    n = split($0, t, /[ \t]+/)
    if (n < 3 || !(t[1] in name)) next
    tot = t[2] + t[3]
    prev = last[t[1]] + 0
    d = (tot >= prev) ? tot - prev : tot
    add[name[t[1]]] += d
    seen[t[1]] = tot
    next
  }
  FILENAME == "usage.txt" { split($0, u, "|"); k++; order[k] = u[1]; total[u[1]] = u[2] + 0; active[u[1]] = u[3]; next }
  END {
    for (p in seen) printf "%s|%.0f\n", p, seen[p] > "@K@_last.new"
    close("@K@_last.new")
    for (i = 1; i <= k; i++) {
      m = order[i]
      a = (add[m] > 0) ? now : active[m]
      printf "%s|%.0f|%s\n", m, total[m] + add[m], a > "usage.txt.new"
    }
    for (m in add) if (!(m in total) && add[m] > 0) printf "%s|%.0f|%s\n", m, add[m], now > "usage.txt.new"
    close("usage.txt.new")
  }
' @K@_peers.txt @K@_last.txt .@K@t usage.txt
[ -f @K@_last.new ] && mv -f @K@_last.new @K@_last.txt
[ -f usage.txt.new ] && mv -f usage.txt.new usage.txt
rm -f .@K@t
exit 0
EOF_WGXC
}
