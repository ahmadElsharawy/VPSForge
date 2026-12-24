#!/bin/bash
# Put the programs that _vpn_programs_fetch got ready in their place. The old one stays as <program>.vpsforge-old, with
# <program>.vpsforge-ran (1 = it was running), until _vpn_programs_settle has seen the new one run. VPN_PROGS = what must be
# settled, as "program:1" or "program:0": the ones replaced now, and any an update cut short left behind.
#   _vpn_programs_swap <vps> <"program ...">
_vpn_programs_swap() {
  local vps="${1:?vps}" p ran new=/usr/local/bin/.vpsforge-new
  VPN_PROGS=""
  for p in $2; do
    if incus exec "$vps" --env P="$p" --env NEW="$new" --env D="$VPN_GUEST_DIR" -- sh -c '
      set -e
      cd /usr/local/bin
      if [ ! -e "$P.vpsforge-old" ]; then   # one left by an update cut short is the last that worked: it stays
        if pgrep -x "$P" >/dev/null; then echo 1; else echo 0; fi > "$P.vpsforge-ran"
        cp -p "$P" "$P.vpsforge-tmp"
        mv -f "$P.vpsforge-tmp" "$P.vpsforge-old"
      fi
      # an update cut short here is finished by the next one; and what runs is the old file, so apply.sh must restart it even
      # when these notes already name the new version
      rm -f "$D/applied.sig"
      case "$P" in xray) rm -f "$D/xray.sig" ;; hysteria) rm -f "$D/hy.sig" ;; sing-box) rm -f "$D/sb.loaded" ;; esac
      mv -f "$NEW/$P" "$P"' </dev/null; then
      echo "  VPN programs: a new $p is in place inside $vps."
    else
      echo "  VPN programs: the new $p could not be put in place inside $vps."
    fi
  done
  for p in xray hysteria sing-box; do
    ran=$(incus exec "$vps" --env P="$p" -- sh -c '
      [ -e "/usr/local/bin/$P.vpsforge-old" ] || exit 0
      cat "/usr/local/bin/$P.vpsforge-ran" 2>/dev/null || echo 1' </dev/null)
    [ -z "$ran" ] || VPN_PROGS="$VPN_PROGS $p:$ran"
  done
  incus exec "$vps" --env NEW="$new" -- sh -c 'rm -rf "$NEW"' </dev/null
  return 0
}
