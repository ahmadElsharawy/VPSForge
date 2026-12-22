#!/bin/bash
# zram swap (compressed swap in RAM, half of the RAM, zstd, priority 100) on the host. The VPN/VPS containers share the host's RAM and
# a short memory peak lands in compressed RAM instead of the OOM killer. Before this function the script and the unit were written
# by hand on every server (VPSForge had no zram code at all), so a formatted, reinstalled or new server came up without them.
# Skipped where the kernel has no zram or there is no systemd. The script does nothing when some zram swap is already on
# (a distro's own zram setup), so it is safe to write again at every update; uninstall removes both files and the swap.
_ensure_host_zram() {
  [ -e "$ZRAM_SYS_DIR/zram0" ] || modprobe zram num_devices=1 >/dev/null 2>&1 || true
  if [ ! -e "$ZRAM_SYS_DIR/zram0" ]; then
    echo "  zram swap: this kernel has no zram, skipped."
    return 0
  fi
  command -v systemctl >/dev/null 2>&1 || return 0
  mkdir -p "$(dirname "$ZRAM_SCRIPT")" "$(dirname "$ZRAM_UNIT")"
  cat > "$ZRAM_SCRIPT" <<'EOF'
#!/bin/bash
# VPSForge zram swap: half of the RAM, zstd, priority 100. Does nothing when a zram swap is already on.
Z=${ZRAM_NAME:-zram0}
S=${ZRAM_SYS_DIR:-/sys/block}
swapon --noheadings --show=NAME 2>/dev/null | grep -q '^/dev/zram' && exit 0
modprobe zram num_devices=1 2>/dev/null
[ -e "$S/$Z" ] || exit 0
ram_kb=$(awk '/^MemTotal:/{print $2}' "${ZRAM_MEMINFO:-/proc/meminfo}")
echo zstd > "$S/$Z/comp_algorithm" 2>/dev/null
echo $(( ram_kb / 2 * 1024 )) > "$S/$Z/disksize" || exit 1
mkswap "/dev/$Z" >/dev/null 2>&1
swapon -p 100 "/dev/$Z"
# swap pages are read one at a time (no read-ahead): the right setting for swap in RAM
sysctl -q -w vm.page-cluster=0 >/dev/null 2>&1
exit 0
EOF
  chmod 755 "$ZRAM_SCRIPT"
  cat > "$ZRAM_UNIT" <<EOF
[Unit]
Description=VPSForge zram swap
After=local-fs.target
[Service]
Type=oneshot
ExecStart=$ZRAM_SCRIPT
RemainAfterExit=yes
[Install]
WantedBy=multi-user.target
EOF
  systemctl daemon-reload >/dev/null 2>&1 || true
  systemctl enable --now vpsforge-zram.service >/dev/null 2>&1 || true
}
