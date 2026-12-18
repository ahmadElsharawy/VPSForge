#!/bin/bash
# Bring every VPN VPS that has AmneziaWG up to the current awg_apply.sh and run it, so a VPS made
# before the kernel module existed moves awg0 from amneziawg-go to the kernel. Runs from the host
# setup (after an update), only once the module is loaded. A VPS whose script is already current is left alone.
vpn_awg_kernel_refresh() {
  local line vps new
  lsmod 2>/dev/null | grep -q '^amneziawg ' || return 0
  new=$(vpn_guest_awg_script)
  vpn_all_vps | while IFS='|' read -r vps _; do
    [ -n "$vps" ] && [ -n "$(vpn_get_awg_port "$vps")" ] || continue
    line=$(incus exec "$vps" -- sh -c 'ip -d link show awg0 2>/dev/null | grep -qw amneziawg && echo kernel' </dev/null 2>/dev/null)
    if [ "$line" = "kernel" ] && printf '%s\n' "$new" | incus exec "$vps" --env D="$VPN_GUEST_DIR" -- sh -c 'cmp -s - "$D/awg_apply.sh"' 2>/dev/null; then
      continue
    fi
    printf '%s\n' "$new" | incus exec "$vps" --env D="$VPN_GUEST_DIR" -- sh -c 'umask 077; cat > "$D/awg_apply.sh"' \
      || { echo "  AmneziaWG: could not update the script inside $vps."; continue; }
    _vpn_guest_run_script "$vps" awg_apply.sh >/dev/null 2>&1 \
      && echo "  AmneziaWG in $vps now runs in the kernel." \
      || echo "  AmneziaWG: the new script failed inside $vps (it keeps running as before)."
  done
}
