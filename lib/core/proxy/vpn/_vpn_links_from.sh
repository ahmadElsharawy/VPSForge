#!/bin/bash
# Print a device's links (Reality, Hysteria2, VLESS+TLS, VLESS+TLS for weak routers, Reality for weak routers), one per line.
# Router links: browser fingerprints pick AES-GCM, slow on CPUs without AES (MT7621 router: 36 Mbps).
#  -TLS-ROUTER: no fp, the client offers ChaCha20 first and Xray uses it (measured 55 Mbps).
#  -REALITY-ROUTER: goes to sing-box (not Xray). fp=chrome: fp=randomized made some client starts send a hello the
#  server refuses (2 of 12 starts on a MT7621 router, 2026-12-22; every connection then fails until a restart). Speed on a
#  CPU without AES depends on the cipher, which the server takes from the client's order: DevGuard routers ship a sing-box
#  that offers ChaCha20 first with fp=chrome, as Chrome itself does on such devices.
#  -TLS-VISION-ROUTER: VLESS+TLS with flow xtls-rprx-vision, served by sing-box (Xray's TLS inbound has no flow);
#  no fp, so the client can offer ChaCha20 first. A flow means the router cannot use kernel TLS (kTLS) on it.
# The only place their format lives: the subscription and "Show the links" both use it.
#  -HY2: the certificate is self-signed (insecure=1), so the link carries its SHA-256 (pinSHA256): the client then
#  accepts only this server's certificate, not anyone who answers on the way.
#   _vpn_links_from <id> <reality_pub> <short_id> <label> <public_port> <reality_sni> <tls_sni> <hy_sni> <hy_udp_port> <sb_tcp_port> <sbtls_tcp_port> [hy_cert_sha256]
_vpn_links_from() {
  local id="$1" pub="$2" sid="$3" label="$4" ext="$5" sni="$6" tls_sni="$7" hy_sni="$8" hy_port="$9" sb_port="${10:-}" sbtls_port="${11:-}" hy_pin="${12:-}"
  [[ "$hy_pin" =~ ^[0-9a-f]{64}$ ]] || hy_pin=""
  echo "vless://${id}@${PUBLIC_IP}:${ext}?encryption=none&flow=xtls-rprx-vision&security=reality&sni=${sni}&fp=chrome&pbk=${pub}&sid=${sid}&type=tcp#${label}-REALITY"
  echo "hysteria2://${id}@${PUBLIC_IP}:${hy_port}/?insecure=1&sni=${hy_sni}${hy_pin:+&pinSHA256=$hy_pin}#${label}-HY2"
  echo "vless://${id}@${PUBLIC_IP}:$((ext + VPN_TLS_PORT_OFFSET))?security=tls&encryption=none&alpn=http/1.1&allowInsecure=1&insecure=1&fp=ios&type=tcp&sni=${tls_sni}#${label}-TLS"
  echo "vless://${id}@${PUBLIC_IP}:$((ext + VPN_TLS_PORT_OFFSET))?security=tls&encryption=none&alpn=http/1.1&allowInsecure=1&insecure=1&type=tcp&sni=${tls_sni}#${label}-TLS-ROUTER"
  [ -z "$sb_port" ] || echo "vless://${id}@${PUBLIC_IP}:${sb_port}?encryption=none&flow=xtls-rprx-vision&security=reality&sni=${sni}&fp=chrome&pbk=${pub}&sid=${sid}&type=tcp#${label}-REALITY-ROUTER"
  [ -z "$sbtls_port" ] || echo "vless://${id}@${PUBLIC_IP}:${sbtls_port}?encryption=none&flow=xtls-rprx-vision&security=tls&alpn=http/1.1&allowInsecure=1&insecure=1&type=tcp&sni=${tls_sni}#${label}-TLS-VISION-ROUTER"
}
