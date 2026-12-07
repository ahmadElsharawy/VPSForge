#!/bin/bash
# Start a third Xray client inside the device VPS for the phone's -REALITY-ROUTER link (socks on 127.0.0.1:1083).
# It uses the pbk, sid and sni of that link (the same as the Xray Reality ones) and fp=random, straight to the sing-box inner port.
client_up_sb() {
  local link id q pbk sid sni
  link=$(vpn_device_sub "$S" "$1" | grep -- '-REALITY-ROUTER$')
  id="${link#vless://}"; id="${id%%@*}"; q="${link#*\?}"; q="${q%%#*}"
  pbk=$(tr '&' '\n' <<< "$q" | sed -n 's/^pbk=//p'); sid=$(tr '&' '\n' <<< "$q" | sed -n 's/^sid=//p'); sni=$(tr '&' '\n' <<< "$q" | sed -n 's/^sni=//p')
  in_c 'pkill -f "[x]ray run -c /root/tsb.json"; sleep 1' >/dev/null 2>&1
  printf '{"inbounds":[{"listen":"127.0.0.1","port":1083,"protocol":"socks"}],"outbounds":[{"protocol":"vless","settings":{"vnext":[{"address":"%s","port":%s,"users":[{"id":"%s","flow":"xtls-rprx-vision","encryption":"none"}]}]},"streamSettings":{"network":"tcp","security":"reality","realitySettings":{"serverName":"%s","fingerprint":"random","publicKey":"%s","shortId":"%s"}}}]}' \
    "$SIP" "$VPN_SB_INNER_PORT" "$id" "$sni" "$pbk" "$sid" | incus exec "$C" -- sh -c 'cat > /root/tsb.json'
  in_c 'nohup /usr/local/bin/xray run -c /root/tsb.json >/root/tsb.log 2>&1 & sleep 2'
}
