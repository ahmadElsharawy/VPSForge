#!/bin/bash
# Put Tailscale in a VPS that has a VPN, as an exit node, from Tailscale's own signed package source. It then waits for
# the owner's sign-in (vpn_ts_status prints the link). Its DNS and routes are not changed and it does not update itself.
# Safe to repeat: a server that is signed in, or a link that waits, is left as it is.
#   vpn_ts_enable <vps>
vpn_ts_enable() {
  local vps="${1:?vps}"
  [ -e /dev/net/tun ] || modprobe tun >/dev/null 2>&1 || true
  if [ -e /dev/net/tun ] && ! incus config device get "$vps" vpsforge-tun type >/dev/null 2>&1; then
    incus config device add "$vps" vpsforge-tun unix-char source=/dev/net/tun path=/dev/net/tun >/dev/null 2>&1 || true
  fi
  incus config set "$vps" user.vpsforge.vpn_ts 1 || return 1
  vpn_ts_guest_script | incus exec "$vps" --env TS_NAME="$vps" -- sh -s
}
