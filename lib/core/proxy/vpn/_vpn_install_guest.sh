#!/bin/bash
# Run package, Xray and Hysteria2 binary installation inside a VPS container.
#   _vpn_install_guest <vps>
_vpn_install_guest() {
  local vps="${1:?vps}"
  incus exec "$vps" -- sh -c '
    set -e
    if command -v apt-get >/dev/null 2>&1; then
      export DEBIAN_FRONTEND=noninteractive
      apt-get -o Acquire::ForceIPv4=true update
      apt-get -o Acquire::ForceIPv4=true install -y --no-install-recommends curl unzip tar ca-certificates qrencode openssl wireguard-tools iptables ethtool
    elif command -v apk >/dev/null 2>&1; then
      apk add --no-cache curl unzip tar ca-certificates libqrencode-tools openssl wireguard-tools iptables ethtool
    elif command -v dnf >/dev/null 2>&1; then
      dnf install -y curl unzip tar ca-certificates qrencode openssl wireguard-tools iptables ethtool
    else
      echo "Unsupported package manager."; exit 1
    fi
    command -v qrencode >/dev/null && command -v openssl >/dev/null
  ' </dev/null || return 1
  _vpn_install_xray "$vps" || return 1
  _vpn_install_hy "$vps" || return 1
  _vpn_install_awg "$vps" || return 1
  _vpn_install_sb "$vps"
}
