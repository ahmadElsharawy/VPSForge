#!/bin/bash
# Install Hysteria2 (official release, pinned version, checksum verified) inside a VPS. Does nothing when the
# right version is already there. DIR: where it goes (/usr/local/bin; _vpn_programs_update tries it elsewhere first).
#   _vpn_install_hy <vps> [dir]
_vpn_install_hy() {
  local vps="${1:?vps}"
  incus exec "$vps" --env VER="$VPN_HY_VERSION" --env BIN="${2:-/usr/local/bin}" -- sh -c '
    set -e
    if $BIN/hysteria version 2>/dev/null | grep -q "Version:.*${VER}$"; then exit 0; fi
    mkdir -p "$BIN"
    case "$(uname -m)" in
      x86_64|amd64) h=amd64 ;;
      aarch64|arm64) h=arm64 ;;
      *) echo "Unsupported CPU: $(uname -m)"; exit 1 ;;
    esac
    t=$(mktemp -d)
    hu="https://github.com/apernet/hysteria/releases/download/app/$VER"
    curl -4 -fsSL -o "$t/hysteria" "$hu/hysteria-linux-$h"
    curl -4 -fsSL -o "$t/hashes.txt" "$hu/hashes.txt"
    want=$(awk -v f="build/hysteria-linux-$h" "\$2 == f { print \$1; exit }" "$t/hashes.txt")
    have=$(sha256sum "$t/hysteria" | cut -d" " -f1)
    [ -n "$want" ] && [ "$want" = "$have" ] || { echo "Hysteria download checksum mismatch."; rm -rf "$t"; exit 1; }
    chmod +x "$t/hysteria"
    "$t/hysteria" version >/dev/null 2>&1 || { echo "Hysteria download is not a working binary."; rm -rf "$t"; exit 1; }
    install -m 755 "$t/hysteria" $BIN/hysteria
    rm -rf "$t"
    $BIN/hysteria version >/dev/null
  ' </dev/null
}
