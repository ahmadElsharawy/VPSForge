#!/bin/bash
# Install amneziawg-go (userspace AmneziaWG) and awg (its tools) inside a VPS: two small static files
# built once by .github/workflows/awg-build.yml, downloaded from this project's release, checked by sha256.
#   _vpn_install_awg <vps>
_vpn_install_awg() {
  local vps="${1:?vps}"
  incus exec "$vps" --env URL="$VPN_AWG_RELEASE_URL" --env SUMS="$VPN_AWG_SHA256" -- sh -c '
    set -e
    case "$(uname -m)" in
      x86_64|amd64) a=amd64 ;;
      aarch64|arm64) a=arm64 ;;
      *) echo "ERROR: AmneziaWG has no build for CPU $(uname -m)."; exit 1 ;;
    esac
    command -v curl >/dev/null 2>&1 || { echo "ERROR: curl is missing in the VPS."; exit 1; }
    t=$(mktemp -d)
    for f in amneziawg-go awg; do
      curl -4 -fsSL --connect-timeout 15 --max-time 300 --retry 2 -o "$t/$f" "$URL/$f-linux-$a"
      want=$(printf "%s\n" $SUMS | awk -F= -v k="$f-linux-$a" "\$1 == k { print \$2 }")
      have=$(sha256sum "$t/$f" | cut -d" " -f1)
      [ -n "$want" ] && [ "$want" = "$have" ] || { echo "ERROR: $f download is damaged (sha256 mismatch)."; rm -rf "$t"; exit 1; }
      install -m 755 "$t/$f" "/usr/local/bin/$f"
    done
    rm -rf "$t"
    /usr/local/bin/awg --version >/dev/null
  ' </dev/null
}
