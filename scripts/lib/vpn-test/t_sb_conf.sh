#!/bin/bash
# Check sing-box's config inside the VPS: has the phone with the same UUID as Xray, flow vision, and the Reality
# private key, short id and handshake SNI of Xray's Reality.
t_sb_conf() {
  incus exec "$S" --env D="$VPN_GUEST_DIR" -- sh -c '
    cd "$D" || exit 1
    . ./apply.env
    id=$(awk -F"|" "\$1 == \"phone\" { print \$2 }" devices.txt)
    grep -q "\"uuid\":\"$id\"" sb.json && grep -q "\"flow\":\"xtls-rprx-vision\"" sb.json \
      && grep -q "\"private_key\": \"$(cat server.key)\"" sb.json && grep -q "\"short_id\": \[\"$(cat short.id)\"\]" sb.json \
      && grep -q "\"server\": \"$SNI\"" sb.json && grep -q "\"privateKey\": \"$(cat server.key)\"" config.json
  ' </dev/null
}
