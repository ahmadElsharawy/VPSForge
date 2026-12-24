#!/bin/bash
# Install Xray (official release, pinned version, checksum verified) inside a VPS. Does nothing when the
# right version is already there. DIR: where it goes (/usr/local/bin; _vpn_programs_fetch tries it elsewhere first).
#   _vpn_install_xray <vps> [dir]
_vpn_install_xray() {
  local vps="${1:?vps}"
  incus exec "$vps" --env VER="$VPN_XRAY_VERSION" --env SUMS="$VPN_XRAY_SHA256" --env BIN="${2:-/usr/local/bin}" -- sh -c '
    set -e
    if $BIN/xray version 2>/dev/null | grep -q "Xray ${VER#v} "; then exit 0; fi
    mkdir -p "$BIN"
    case "$(uname -m)" in
      x86_64|amd64) a=64 ;;
      aarch64|arm64) a=arm64-v8a ;;
      *) echo "Unsupported CPU: $(uname -m)"; exit 1 ;;
    esac
    t=$(mktemp -d)
    u="https://github.com/XTLS/Xray-core/releases/download/$VER/Xray-linux-$a.zip"
    curl -4 -fsSL --connect-timeout 15 --max-time 300 -o "$t/x.zip" "$u"
    want=$(printf "%s\n" $SUMS | awk -F= -v k="$a" "\$1 == k { print \$2 }")
    have=$(sha256sum "$t/x.zip" | cut -d" " -f1)
    [ -n "$want" ] && [ "$want" = "$have" ] || { echo "Xray download checksum mismatch."; rm -rf "$t"; exit 1; }
    unzip -o -q "$t/x.zip" xray -d "$t"
    install -m 755 "$t/xray" $BIN/xray
    rm -rf "$t"
    $BIN/xray version >/dev/null
  ' </dev/null
}
