#!/bin/bash
# Bring Xray, Hysteria2 and sing-box inside a VPN VPS to the versions of this release (they were installed only when the
# VPN was made). A program is touched only when its version differs: the new one is downloaded beside it, checked with
# the settings in use, and only then put in its place; the old one stays as <program>.vpsforge-old until
# _vpn_programs_settle has seen the new one run. VPN_PROGS = what was replaced, as "program:1" (it was running) or
# "program:0"; the caller applies the settings, which restarts them. A program that is missing is not added here.
#   _vpn_programs_update <vps>
_vpn_programs_update() {
  local vps="${1:?vps}" p want install state new=/usr/local/bin/.vpsforge-new
  VPN_PROGS=""
  for p in xray hysteria sing-box; do
    case "$p" in
      xray) want="^Xray ${VPN_XRAY_VERSION#v} "; install=_vpn_install_xray ;;
      hysteria) want="Version:.*[[:space:]]${VPN_HY_VERSION}\$"; install=_vpn_install_hy ;;
      sing-box) want="sing-box version ${VPN_SB_VERSION#v}\$"; install=_vpn_install_sb ;;
    esac
    state=$(incus exec "$vps" --env P="$p" --env WANT="$want" -- sh -c '
      [ -x "/usr/local/bin/$P" ] || { echo missing; exit 0; }
      if "/usr/local/bin/$P" version 2>/dev/null | grep -q "$WANT"; then echo same; else echo old; fi' </dev/null 2>/dev/null)
    [ "$state" = old ] || continue
    if ! "$install" "$vps" "$new" >/dev/null 2>&1; then
      echo "  VPN programs: the new $p could not be downloaded inside $vps; the old one keeps running."
    elif state=$(incus exec "$vps" --env P="$p" --env NEW="$new" --env D="$VPN_GUEST_DIR" -- sh -c '
      set -e
      case "$P" in
        xray) [ ! -f "$D/config.json" ] || "$NEW/$P" run -test -c "$D/config.json" ;;
        sing-box) [ ! -f "$D/sb.json" ] || "$NEW/$P" check -c "$D/sb.json" ;;
        *) "$NEW/$P" version ;;
      esac >/dev/null 2>&1
      if pgrep -x "$P" >/dev/null; then ran=1; else ran=0; fi
      cp -p "/usr/local/bin/$P" "/usr/local/bin/$P.vpsforge-old"
      rm -f "$D/applied.sig"   # an update cut short here is finished by the next one
      mv -f "$NEW/$P" "/usr/local/bin/$P"
      echo "$ran"' </dev/null); then
      VPN_PROGS="$VPN_PROGS $p:$state"
      echo "  VPN programs: a new $p is in place inside $vps."
    else
      echo "  VPN programs: the new $p does not accept the settings inside $vps; the old one keeps running."
    fi
    incus exec "$vps" --env NEW="$new" -- sh -c 'rm -rf "$NEW"' </dev/null
  done
  return 0
}
