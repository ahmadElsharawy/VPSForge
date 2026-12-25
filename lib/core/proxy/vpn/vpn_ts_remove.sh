#!/bin/bash
# Take the Tailscale that VPSForge put in a VPS out of it: signed out, then the program, its keys and its package source.
# Does nothing where VPSForge did not put it.
#   vpn_ts_remove <vps>
vpn_ts_remove() {
  local vps="${1:?vps}"
  [ "$(incus config get "$vps" user.vpsforge.vpn_ts 2>/dev/null)" = 1 ] || return 0
  if is_vps_running "$vps"; then
    incus exec "$vps" -- sh -c '
      systemctl stop vpsforge-ts-login ts-login >/dev/null 2>&1 || true
      timeout 15 tailscale logout >/dev/null 2>&1 || true
      apt-mark unhold tailscale >/dev/null 2>&1 || true
      DEBIAN_FRONTEND=noninteractive apt-get purge -y -qq tailscale >/dev/null 2>&1 || true
      rm -rf /var/lib/tailscale
      rm -f /etc/sysctl.d/99-vpsforge-ts.conf
      sysctl -q -w net.ipv6.conf.all.forwarding=0 || true
      rm -f /etc/apt/sources.list.d/tailscale.list /usr/share/keyrings/tailscale-archive-keyring.gpg
    ' </dev/null >/dev/null 2>&1 || true
  fi
  incus config unset "$vps" user.vpsforge.vpn_ts >/dev/null 2>&1 || true
}
