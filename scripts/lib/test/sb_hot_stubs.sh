#!/bin/bash
# Fake sing-box, xray, systemctl, iptables / ip6tables and ip for the sing-box hot-change tests (state in folder $1).
sb_hot_stubs() {
  local d="$1"
  mkdir -p "$d/bin" "$d/systemd" "$d/run-systemd" "$d/proc" "$d/ipt"
  cat > "$d/bin/sing-box" <<'EOF_SB'
#!/bin/sh
case "$1" in
  generate) c=$(( $(cat "$T/uuidn" 2>/dev/null || echo 0) + 1 )); echo "$c" > "$T/uuidn"; echo "spare-$c" ;;
  check) [ -f "$T/check.fail" ] && { echo "bad config"; exit 1; } ;;
esac
exit 0
EOF_SB
  cat > "$d/bin/xray" <<'EOF_XR'
#!/bin/sh
c=$(( $(cat "$T/xrayn" 2>/dev/null || echo 0) + 1 )); echo "$c" > "$T/xrayn"; echo "fresh-$c"
EOF_XR
  # "restart" does what systemd does: runs the unit's ExecStartPre, then the process reads sb.json
  cat > "$d/bin/systemctl" <<'EOF_SC'
#!/bin/sh
case "$1" in
  restart)
    echo restart >> "$T/restarts"
    [ -f "$T/restart.fail" ] && exit 1
    pre=$(sed -n 's/^ExecStartPre=-//p' "$T/systemd/vpsforge-singbox.service")
    $pre
    cp -f "$T/sb.json" "$T/running.json"
    mkdir -p "$T/proc/1"; echo sing-box > "$T/proc/1/comm" ;;
  stop) echo stop >> "$T/stops"; rm -rf "$T/proc/1" "$T/running.json" ;;
esac
exit 0
EOF_SC
  # rules are lines in $T/ipt/<tool>/<table>/<chain>; "noblock" makes REJECT and DROP fail like a missing kernel module
  cat > "$d/bin/iptables" <<'EOF_IP'
#!/bin/sh
tool=${0##*/}; table=filter
if [ "$1" = -t ]; then table=$2; shift 2; fi
op=$1; chain=$2; shift 2
dir="$T/ipt/$tool/$table"; [ -d "$dir" ] || mkdir -p "$dir"; f="$dir/$chain"
# is the rule "$*" in the chain file? (shell only: a process per call is slow on Windows)
case "$op" in
  -C|-D) found=0; if [ -f "$f" ]; then while IFS= read -r line; do [ "$line" = "$*" ] && found=1; done < "$f"; fi ;;
esac
case "$op" in
  -N) [ -f "$f" ] && exit 1; : > "$f" ;;
  -F) [ -f "$f" ] || exit 1; : > "$f" ;;
  -S) [ -f "$f" ] || exit 1; while IFS= read -r line; do echo "-A $chain $line"; done < "$f" ;;
  -C) [ "$found" = 1 ] ;;
  -A|-I)
    if [ -f "$T/noblock" ]; then case "$*" in *"-j REJECT"*|*"-j DROP"*) exit 1 ;; esac; fi
    if [ "$op" = -I ]; then
      shift
      new="$*"
      if [ -f "$f" ]; then while IFS= read -r line; do new="$new
$line"; done < "$f"; fi
      printf '%s\n' "$new" > "$f"
    else
      echo "$*" >> "$f"
    fi ;;
  -D)
    [ "$found" = 1 ] || exit 1
    keep=""; gone=0
    while IFS= read -r line; do
      if [ "$gone" = 0 ] && [ "$line" = "$*" ]; then gone=1; continue; fi
      keep="$keep$line
"
    done < "$f"
    printf '%s' "$keep" > "$f" ;;
  -L)
    echo "Chain $chain"; echo "pkts bytes"
    while read -r _ _ _ mark _; do
      b=0; [ "$tool" = iptables ] && [ -f "$T/bytes.$mark" ] && b=$(cat "$T/bytes.$mark")
      echo "1 $b"
    done < "$f" ;;
esac
EOF_IP
  cp "$d/bin/iptables" "$d/bin/ip6tables"
  printf '#!/bin/sh\nexit 0\n' > "$d/bin/ip"
  chmod +x "$d/bin/"*
}
