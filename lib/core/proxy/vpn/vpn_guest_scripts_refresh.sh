#!/bin/bash
# Bring check.sh and wg_apply.sh inside every VPN VPS up to the current version: a VPS made before keeps its old copy for ever
# otherwise, and check.sh is where the 5-minute self-heal of wg0/awg0 lives. Runs from the host setup after an update. Only a script
# that differs is rewritten, nothing is run (the self-heal runs the apply script when an interface is down), except the DNS
# cache setup for a VPS that does not use one yet.
vpn_guest_scripts_refresh() {
  local vps name new
  vpn_all_vps | while IFS='|' read -r vps _; do
    [ -n "$vps" ] && is_vps_running "$vps" || continue
    for name in check wg_apply; do
      case "$name" in check) new=$(vpn_guest_check_script) ;; *) new=$(vpn_guest_wg_script) ;; esac
      printf '%s\n' "$new" | incus exec "$vps" --env D="$VPN_GUEST_DIR" --env N="$name.sh" -- sh -c 'cmp -s - "$D/$N"' 2>/dev/null && continue
      printf '%s\n' "$new" | incus exec "$vps" --env D="$VPN_GUEST_DIR" --env N="$name.sh" -- sh -c 'umask 077; cat > "$D/$N"' \
        && echo "  VPN scripts: $name.sh updated inside $vps." \
        || echo "  VPN scripts: could not update $name.sh inside $vps."
    done
    # a VPN made before the DNS cache gets it now (nothing happens when it is already in place)
    incus exec "$vps" -- grep -qs "^nameserver 127.0.0.1" /etc/resolv.conf || vpn_guest_dns "$vps"
  done
  return 0
}
