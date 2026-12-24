#!/bin/bash
# After the settings were applied with new programs (_vpn_programs_swap): each one that was running must run again, the
# new file, and still be the same process a few seconds later. One that does not goes back to the old file.
# Returns 1 when something went back: the caller applies the settings again. APPLIED no: the apply itself failed, all go back.
#   _vpn_programs_settle <vps> <"program:ran ..."> <applied yes|no>
_vpn_programs_settle() {
  local vps="${1:?vps}" progs="$2" applied="${3:-yes}" x p back=0
  for x in $progs; do
    p=${x%%:*}
    if [ "$applied" = yes ] && { [ "${x#*:}" != 1 ] || incus exec "$vps" --env P="$p" -- sh -c '
      sleep 3; a=$(pgrep -x "$P" | head -n 1); [ -n "$a" ] || exit 1
      [ "$(readlink "/proc/$a/exe")" = "/usr/local/bin/$P" ] || exit 1
      sleep 4; [ "$(pgrep -x "$P" | head -n 1)" = "$a" ]' </dev/null; }; then
      incus exec "$vps" --env P="$p" -- sh -c 'rm -f "/usr/local/bin/$P.vpsforge-old" "/usr/local/bin/$P.vpsforge-ran"' </dev/null
    else
      echo "  VPN programs: the new $p did not start inside $vps; going back to the old one (tried again at the next update)."
      incus exec "$vps" --env P="$p" --env D="$VPN_GUEST_DIR" -- sh -c '
        rm -f "$D/applied.sig"
        case "$P" in xray) rm -f "$D/xray.sig" ;; hysteria) rm -f "$D/hy.sig" ;; sing-box) rm -f "$D/sb.loaded" ;; esac
        mv -f "/usr/local/bin/$P.vpsforge-old" "/usr/local/bin/$P" && rm -f "/usr/local/bin/$P.vpsforge-ran"' </dev/null \
        || echo "  VPN programs: ERROR: the old $p could not be put back inside $vps."
      back=1
    fi
  done
  return "$back"
}
