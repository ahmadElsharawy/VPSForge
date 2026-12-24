#!/bin/bash
# Print what a device's links need from inside a VPS: the Reality public key (line 1), the short id (line 2) and,
# on a line starting "pin=", the SHA-256 of the Hysteria2 certificate (nothing there when it cannot be read).
#   _vpn_guest_keys <vps>
_vpn_guest_keys() {
  local vps="${1:?vps}"
  incus exec "$vps" --env D="$VPN_GUEST_DIR" -- sh -c '
    cat "$D/server.pub" "$D/short.id" || exit 1
    echo
    openssl x509 -in "$D/hy.crt" -noout -fingerprint -sha256 2>/dev/null | sed "s/^.*=//; s/://g" | tr A-F a-f | sed "s/^/pin=/"
  ' </dev/null 2>/dev/null
}
