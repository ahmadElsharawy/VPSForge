#!/bin/bash
# Put back the sysctl values VPSForge changed (the old values saved in $PRE_INSTALL_DIR/sysctl.orig).
uninstall_restore_sysctl() {
  local file="$PRE_INSTALL_DIR/sysctl.orig" line key val
  [ -f "$file" ] || return 0
  while IFS= read -r line; do
    key="${line%%=*}"; val="${line#*=}"
    [[ "$key" =~ ^[a-z0-9_.]+$ ]] || continue
    uninstall_run sysctl -w "$key=$val"
  done < "$file"
}
