#!/bin/bash
# Did everything come back after a reboot? Run on a REAL host as root, once before the reboot and once after:
#   sudo bash scripts/reboot-check.sh save [file]      write the state of the server and its VPSs
#   sudo bash scripts/reboot-check.sh compare [file]   read the state again and show what differs (exit 1 if it does)
#   sudo bash scripts/reboot-check.sh show             print the state
# Read only: it changes nothing on the server or in a VPS (no counter is reset) and writes only the file.
# Default file: /root/vpsforge-reboot-check.txt (it survives the reboot; /tmp would not).
set -uo pipefail

for f in "$(dirname "$0")/lib/reboot-check"/*.sh; do . "$f"; done

mode="${1:-}"
file="${2:-/root/vpsforge-reboot-check.txt}"
case "$mode" in save|compare|show) ;; *) echo "Usage: $0 save|compare|show [file]"; exit 2 ;; esac
[ "$(id -u)" = 0 ] || { echo "ERROR: run it as root (sudo)."; exit 2; }
umask 077

case "$mode" in
  show) rc_snapshot ;;
  save)
    rc_snapshot > "$file"
    [ -s "$file" ] || { echo "ERROR: nothing could be written to $file."; exit 2; }
    echo "Saved $(wc -l < "$file" | tr -d ' ') lines to $file. Reboot, then: sudo bash $0 compare $file" ;;
  compare)
    [ -s "$file" ] || { echo "ERROR: $file is missing; run '$0 save' before the reboot."; exit 2; }
    now=$(mktemp) || exit 2
    rc_snapshot > "$now"
    rc_compare "$file" "$now"; code=$?
    rm -f "$now"
    exit "$code" ;;
esac
