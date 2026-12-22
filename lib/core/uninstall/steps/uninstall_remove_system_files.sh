#!/bin/bash
# Remove cron job, login hook, kernel-module and sysctl files, and the swap file and the zram swap;
# restore the original ip_forward value and the sysctl values saved in sysctl.orig.
uninstall_remove_system_files() {
  local original_forward=""
  echo "[4/7] Removing system settings VPSForge added..."

  uninstall_run rm -f /etc/cron.d/vpsforge-quota /etc/profile.d/vpsforge-autostart.sh \
    /etc/modules-load.d/vpsforge.conf /etc/modules-load.d/vpsforge-awg.conf /etc/sysctl.d/99-vpsforge-nesting.conf /etc/sysctl.d/99-vpsforge-net.conf /etc/sysctl.d/99-incus-forwarding.conf \
    /etc/systemd/journald.conf.d/vpsforge.conf /etc/modprobe.d/vpsforge-zfs.conf

  # the AmneziaWG kernel module built with DKMS (_ensure_host_awg_kmod)
  if [ -d "/usr/src/amneziawg-$VPN_AWG_KMOD_VERSION" ]; then
    uninstall_run modprobe -r amneziawg
    uninstall_run dkms remove -m amneziawg -v "$VPN_AWG_KMOD_VERSION" --all
    uninstall_run rm -rf "/usr/src/amneziawg-$VPN_AWG_KMOD_VERSION"
  fi

  # zram swap (_ensure_host_zram): swap off and reset the device, then remove the unit and the script
  if [ -e "$ZRAM_UNIT" ]; then
    uninstall_run systemctl disable --now vpsforge-zram.service
    uninstall_run swapoff /dev/zram0
    [ "${UNINSTALL_DRY_RUN:-0}" = "1" ] || echo 1 > /sys/block/zram0/reset 2>/dev/null || true
    uninstall_run rm -f "$ZRAM_UNIT" "$ZRAM_SCRIPT"
  fi

  if [ -e "$SWAPFILE_PATH" ]; then
    uninstall_run swapoff "$SWAPFILE_PATH"
    uninstall_run rm -f "$SWAPFILE_PATH"
    [ "${UNINSTALL_DRY_RUN:-0}" = "1" ] || sed -i "\|$SWAPFILE_PATH|d" /etc/fstab 2>/dev/null || true
  fi

  uninstall_restore_ufw
  uninstall_restore_sysctl

  [ -f "$PRE_INSTALL_DIR/ip_forward" ] && original_forward=$(cat "$PRE_INSTALL_DIR/ip_forward")
  if [[ "$original_forward" =~ ^[01]$ ]]; then
    uninstall_run sysctl -w "net.ipv4.ip_forward=$original_forward"
  fi
}
