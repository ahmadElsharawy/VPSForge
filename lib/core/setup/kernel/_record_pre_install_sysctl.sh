#!/bin/bash
# Save the current value of a sysctl in $PRE_INSTALL_DIR/sysctl.orig ("key=value") the first time VPSForge
# is about to change it, so "vpsforge uninstall" can put the old value back. Already recorded keys are kept.
#   _record_pre_install_sysctl <key>
_record_pre_install_sysctl() {
  local key="${1:?key}" val file="$PRE_INSTALL_DIR/sysctl.orig"
  mkdir -p "$PRE_INSTALL_DIR" || return 0
  grep -q "^${key}=" "$file" 2>/dev/null && return 0
  val=$(sysctl -n "$key" 2>/dev/null | tr '\t' ' ') || return 0
  [ -n "$val" ] || return 0
  echo "${key}=${val}" >> "$file"
}
