#!/bin/bash
# Install sing-box (official release, pinned version, sha256 checked) inside a VPS. Does nothing when
# the right version is already there.
#   _vpn_install_sb <vps>
_vpn_install_sb() {
  local vps="${1:?vps}"
  incus exec "$vps" --env VER="$VPN_SB_VERSION" --env SUMS="$VPN_SB_SHA256" -- sh -c '
    set -e
    v=${VER#v}
    if /usr/local/bin/sing-box version 2>/dev/null | grep -q "sing-box version $v\$"; then exit 0; fi
    case "$(uname -m)" in
      x86_64|amd64) a=amd64 ;;
      aarch64|arm64) a=arm64 ;;
      *) echo "ERROR: sing-box has no build for CPU $(uname -m)."; exit 1 ;;
    esac
    command -v curl >/dev/null 2>&1 || { echo "ERROR: curl is missing in the VPS."; exit 1; }
    t=$(mktemp -d)
    f="sing-box-$v-linux-$a"
    curl -4 -fsSL --retry 3 -o "$t/s.tgz" "https://github.com/SagerNet/sing-box/releases/download/$VER/$f.tar.gz"
    want=$(printf "%s\n" $SUMS | awk -F= -v k="$a" "\$1 == k { print \$2 }")
    have=$(sha256sum "$t/s.tgz" | cut -d" " -f1)
    [ -n "$want" ] && [ "$want" = "$have" ] || { echo "ERROR: sing-box download is damaged (sha256 mismatch)."; rm -rf "$t"; exit 1; }
    tar -xzf "$t/s.tgz" -C "$t" "$f/sing-box"
    install -m 755 "$t/$f/sing-box" /usr/local/bin/sing-box
    rm -rf "$t"
    /usr/local/bin/sing-box version >/dev/null
  ' </dev/null
}
