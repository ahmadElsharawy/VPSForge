#!/bin/bash
# Print the script that vpn_ts_enable runs inside the VPS (TS_NAME: its name in Tailscale; not NAME, which os-release sets).
vpn_ts_guest_script() {
  cat <<'GUEST'
set -e
. /etc/os-release
case "$ID" in ubuntu|debian) ;; *) echo "ERROR: Tailscale here needs Ubuntu or Debian."; exit 1 ;; esac
[ -d /run/systemd/system ] && [ -c /dev/net/tun ] || { echo "ERROR: Tailscale needs systemd and /dev/net/tun."; exit 1; }
if ! command -v tailscale >/dev/null; then
  export DEBIAN_FRONTEND=noninteractive
  src="https://pkgs.tailscale.com/stable/$ID/$VERSION_CODENAME"
  list=/etc/apt/sources.list.d/tailscale.list
  install -d -m 755 /usr/share/keyrings
  curl -fsS --connect-timeout 15 -m 60 "$src.noarmor.gpg" -o /usr/share/keyrings/tailscale-archive-keyring.gpg
  curl -fsS --connect-timeout 15 -m 60 "$src.tailscale-keyring.list" -o "$list"
  apt-get update -qq -o Dir::Etc::sourcelist="$list" -o Dir::Etc::sourceparts=- >/dev/null
  apt-get install -y -qq tailscale >/dev/null 2>&1 || { echo "ERROR: Tailscale could not be installed."; exit 1; }
  apt-mark hold tailscale >/dev/null
fi
# An exit node passes on its owner's traffic. Tailscale wants both on, or it warns and may not relay.
printf 'net.ipv4.ip_forward=1\nnet.ipv6.conf.all.forwarding=1\n' > /etc/sysctl.d/99-vpsforge-ts.conf
sysctl -q -p /etc/sysctl.d/99-vpsforge-ts.conf || echo "WARNING: IP forwarding could not be turned on."
systemctl enable -q --now tailscaled
tailscale set --auto-update=false >/dev/null 2>&1 || true
state=$(tailscale status --json 2>/dev/null | sed -n 's/^ *"BackendState": "\(.*\)",*$/\1/p')
link=$(tailscale status --json 2>/dev/null | sed -n 's/^ *"AuthURL": "\(.*\)",*$/\1/p')
if [ "$state" != Running ] && [ -z "$link" ]; then
  # In the background: it ends by itself when the owner has signed in.
  systemctl stop vpsforge-ts-login >/dev/null 2>&1 || true
  systemctl reset-failed vpsforge-ts-login >/dev/null 2>&1 || true
  systemd-run -q --unit=vpsforge-ts-login tailscale up --advertise-exit-node --accept-dns=false --accept-routes=false --hostname="$TS_NAME"
fi
GUEST
}
