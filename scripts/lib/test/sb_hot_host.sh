#!/bin/bash
# Run a host function (vpn_add_device, vpn_remove_device, ...) against the fake VPS in folder $1: "incus exec" runs
# the command here, and applying the VPN runs sb_apply.sh with a pool of 3 spares.
sb_hot_host() {
  local T="$1"; shift
  (
    export T
    VPN_GUEST_DIR="$T"
    is_vps_running() { return 0; }
    vpn_get_port() { echo 51990; }
    vpn_sub_forget() { return 0; }
    vpn_guest_check() { PATH="$T/bin:$PATH" sh "$T/sb_collect.sh"; }
    vpn_guest_apply() { PATH="$T/bin:$PATH" SB_SPARES=3 sh "$T/sb_apply.sh" >> "$T/apply.out" 2>&1; return 0; }
    incus() {
      local kv=()
      shift 2
      while [ "$1" != "--" ]; do case "$1" in --env) kv+=("$2"); shift ;; esac; shift; done
      shift
      env "${kv[@]}" PATH="$T/bin:$PATH" sh -c "${3//\/usr\/local\/bin\/xray/$T/bin/xray}"
    }
    "$@"
  )
}
