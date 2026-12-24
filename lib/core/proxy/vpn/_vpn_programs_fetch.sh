#!/bin/bash
# Get the programs of this release ready inside a VPN VPS (Xray, Hysteria2, sing-box: they were installed only when the VPN
# was made). Only one whose version differs is downloaded, beside the running one, and tried with the settings in use;
# nothing that runs is touched. VPN_NEW = what is ready for _vpn_programs_swap. A program that is missing is not added.
#   _vpn_programs_fetch <vps>
_vpn_programs_fetch() {
  local vps="${1:?vps}" p want install state new=/usr/local/bin/.vpsforge-new
  VPN_NEW=""
  incus exec "$vps" --env NEW="$new" -- sh -c 'rm -rf "$NEW"' </dev/null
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
    elif incus exec "$vps" --env P="$p" --env NEW="$new" --env D="$VPN_GUEST_DIR" -- sh -c '
      case "$P" in
        xray) [ ! -f "$D/config.json" ] || "$NEW/$P" run -test -c "$D/config.json" ;;
        sing-box) [ ! -f "$D/sb.json" ] || "$NEW/$P" check -c "$D/sb.json" ;;
        *) "$NEW/$P" version ;;
      esac >/dev/null 2>&1' </dev/null; then
      VPN_NEW="$VPN_NEW $p"
    else
      echo "  VPN programs: the new $p does not accept the settings inside $vps; the old one keeps running."
    fi
  done
  return 0
}
