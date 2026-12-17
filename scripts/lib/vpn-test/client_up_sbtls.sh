#!/bin/bash
# Start an Xray client inside the device VPS for the phone's -TLS-VISION-ROUTER link (socks on 127.0.0.1:1084):
# VLESS over plain TLS with flow xtls-rprx-vision, straight to sing-box's TLS+Vision inner port; the self-signed
# certificate is pinned by its SHA-256, like client_up_tls.
client_up_sbtls() {
  local link id sni pin
  link=$(vpn_device_sub "$S" "$1" | grep -- '-TLS-VISION-ROUTER$')
  [ -n "$link" ] || return 1
  id="${link#vless://}"; id="${id%%@*}"
  sni=$(vpn_get_sni "$S" tls)
  pin=$(incus exec "$S" -- sh -c "openssl x509 -in $VPN_GUEST_DIR/tls.crt -outform DER | sha256sum | cut -d' ' -f1" </dev/null)
  in_c 'pkill -f "[x]ray run -c /root/tsbt.json"; sleep 1' >/dev/null 2>&1
  printf '{"inbounds":[{"listen":"127.0.0.1","port":1084,"protocol":"socks"}],"outbounds":[{"protocol":"vless","settings":{"vnext":[{"address":"%s","port":%s,"users":[{"id":"%s","flow":"xtls-rprx-vision","encryption":"none"}]}]},"streamSettings":{"network":"tcp","security":"tls","tlsSettings":{"serverName":"%s","alpn":["http/1.1"],"pinnedPeerCertSha256":"%s"}}}]}' \
    "$SIP" "$VPN_SBTLS_INNER_PORT" "$id" "$sni" "$pin" | incus exec "$C" -- sh -c 'cat > /root/tsbt.json'
  in_c 'nohup /usr/local/bin/xray run -c /root/tsbt.json >/root/tsbt.log 2>&1 & sleep 2'
}
