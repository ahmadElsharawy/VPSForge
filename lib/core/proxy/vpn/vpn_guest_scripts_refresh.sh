#!/bin/bash
# Bring every script inside every VPN VPS up to the current version after an update, and apply the new settings once: a VPS
# made before keeps its old copies for ever otherwise, so a fix in the VPN's configuration never reaches it. Runs from the
# host setup. The programs follow the same way (_vpn_programs_fetch, _swap, _settle).
# Only a script that differs is rewritten. The services are restarted (vpn_guest_apply) only when a script that
# builds their configuration differs from the one last applied, so a failed apply is tried again the next time.
vpn_guest_scripts_refresh() {
  local vps name new applied lock="${PENDING_DIR:-/tmp}/.vpn-refresh.lock"
  (
  # One at a time: two launches right after an update would share the download folder. The second waits, then finds nothing
  # to do (or finishes what the first left). The lock goes with the process, so one that was killed holds nobody.
  if command -v flock >/dev/null 2>&1 && { exec 205>"$lock"; } 2>/dev/null && ! flock -n 205; then
    echo "  VPN scripts: another vpsforge is updating the VPNs; waiting for it."
    if ! flock -w 900 205; then echo "  VPN scripts: it is still running; the VPNs are left to it."; exit 0; fi
  fi
  vpn_all_vps | while IFS='|' read -r vps _; do
    [ -n "$vps" ] && is_vps_running "$vps" || continue
    # what takes time (downloads, packages) comes first, while everything still runs as it was
    _vpn_programs_fetch "$vps" </dev/null
    _vpn_ensure_ethtool "$vps"   # wg_apply.sh and awg_apply.sh need it; a VPN made before does not have it
    vpn_guest_dns "$vps" </dev/null   # a VPN made before the DNS cache gets it, one with older settings the new ones
    # from here to the end the 5-minute check stands aside (check.sh): it would apply half of the new files by itself
    incus exec "$vps" --env D="$VPN_GUEST_DIR" -- sh -c ': > "$D/updating"' </dev/null
    for name in check wg_apply wg_collect awg_apply awg_collect sb_apply sb_collect hy_collect apply; do
      case "$name" in
        check) new=$(vpn_guest_check_script) ;;
        wg_apply) new=$(vpn_guest_wg_script) ;;
        wg_collect) new=$(vpn_guest_wg_collect_script) ;;
        awg_apply) new=$(vpn_guest_awg_script) ;;
        awg_collect) new=$(vpn_guest_awg_collect_script) ;;
        sb_apply) new=$(vpn_guest_sb_script) ;;
        sb_collect) new=$(vpn_guest_sb_collect_script) ;;
        hy_collect) new=$(vpn_guest_hy_collect_script) ;;
        apply) new=$(vpn_guest_apply_script) ;;
      esac
      printf '%s\n' "$new" | incus exec "$vps" --env D="$VPN_GUEST_DIR" --env N="$name.sh" -- sh -c 'cmp -s - "$D/$N"' 2>/dev/null && continue
      printf '%s\n' "$new" | incus exec "$vps" --env D="$VPN_GUEST_DIR" --env N="$name.sh" -- sh -c 'umask 077; cat > "$D/$N"' \
        && echo "  VPN scripts: $name.sh updated inside $vps." \
        || echo "  VPN scripts: could not update $name.sh inside $vps."
    done
    _vpn_programs_swap "$vps" "$VPN_NEW" </dev/null
    applied=yes
    if ! incus exec "$vps" --env D="$VPN_GUEST_DIR" -- sh -c '[ "$(cd "$D" && cat apply.sh wg_apply.sh awg_apply.sh sb_apply.sh 2>/dev/null | sha256sum)" = "$(cat "$D/applied.sig" 2>/dev/null)" ]' </dev/null; then
      echo "  VPN scripts: applying the new settings inside $vps (the VPN restarts once)."
      vpn_guest_apply "$vps" </dev/null >/dev/null || applied=no
    fi
    if [ -n "$VPN_PROGS" ] && ! _vpn_programs_settle "$vps" "$VPN_PROGS" "$applied" </dev/null; then
      applied=yes
      vpn_guest_apply "$vps" </dev/null >/dev/null || applied=no
    fi
    incus exec "$vps" --env D="$VPN_GUEST_DIR" -- sh -c 'rm -f "$D/updating"' </dev/null
    [ "$applied" = yes ] || echo "  VPN scripts: the new settings could not be applied inside $vps; it is tried again next time."
  done
  )
  return 0
}
