#!/bin/bash
# Print the script that lives inside the VPS (/etc/vpsforge-vpn/apply.sh).
# It builds Xray's config.json (VLESS+Reality and VLESS+TLS inbounds) and Hysteria2's hy.yaml from
# devices.txt (devices that are switched off are left out of every protocol), checks the Xray config,
# and (re)starts the vpsforge-vpn (Xray) and vpsforge-hy2 (Hysteria2) services, which also start
# again after a reboot. A failing config never takes down the service that already works.
# Run inside the VPS with:
#   PORT=<8443> SNI=<site> API=<10085> TLS_PORT=<18443> HY_PORT=<18444> HY_MASQ=<url> [WG_PORT AWG_PORT SB_PORT SBTLS_PORT] sh apply.sh
vpn_guest_apply_script() {
  cat <<'EOF_APPLY'
#!/bin/sh
set -e
D=/etc/vpsforge-vpn
cd "$D"
umask 077
# The settings come from the server (vpn_guest_apply). They are saved here, so a run started from
# inside the VPS (check.sh switching a device off) builds exactly the same configs.
if [ -n "${PORT:-}" ] && [ -n "${TLS_PORT:-}" ] && [ -n "${HY_PORT:-}" ] && [ -n "${HY_MASQ:-}" ]; then
  # this server's public address: kept from the last run when this one did not get it
  [ -n "${HOST_IP:-}" ] || HOST_IP=$(sed -n "s/^HOST_IP='\(.*\)'\$/\1/p" apply.env 2>/dev/null)
  {
    echo "HOST_IP='${HOST_IP:-}'"
    echo "PORT='$PORT'"
    echo "SNI='$SNI'"
    echo "API='$API'"
    echo "TLS_PORT='$TLS_PORT'"
    echo "HY_PORT='$HY_PORT'"
    echo "HY_MASQ='$HY_MASQ'"
    echo "WG_PORT='${WG_PORT:-}'"
    echo "AWG_PORT='${AWG_PORT:-}'"
    echo "SB_PORT='${SB_PORT:-}'"
    echo "SBTLS_PORT='${SBTLS_PORT:-}'"
  } > apply.env.new
  mv -f apply.env.new apply.env
elif [ -f apply.env ]; then
  . ./apply.env
fi
for v in PORT SNI API TLS_PORT HY_PORT HY_MASQ; do
  eval "val=\${$v:-}"
  [ -n "$val" ] || { echo "ERROR: VPN setting $v is missing; nothing was changed." >&2; exit 1; }
done
touch devices.txt
# Addresses VPN users must never reach, besides the private ranges every protocol rejects: this server's public
# address, the gateway (the host's bridge address) and this VPS's own addresses. One per line; Xray, Hysteria2,
# sing-box, WireGuard and AmneziaWG all read this file (so does the start after a reboot).
{
  [ -z "${HOST_IP:-}" ] || echo "$HOST_IP"
  ip -4 route show default 2>/dev/null | awk '{ print $3; exit }'
  ip -4 -o addr show scope global 2>/dev/null | awk '{ sub("/.*", "", $4); print $4 }'
} | awk 'NF && !seen[$0]++' > blocked_ips.txt
blk=""
while read -r bip; do
  [ -n "$bip" ] || continue
  blk="$blk, \"$bip\""
done < blocked_ips.txt
# TCP tuning of this VPS (its own network namespace): BBR with bigger buffers. Settings the kernel refuses
# (BBR not loaded on the host, a read-only value) are skipped. Saved in sysctl.d so a reboot keeps them.
if grep -qw bbr /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null; then
  mkdir -p /etc/sysctl.d 2>/dev/null || true
  {
    echo "net.ipv4.tcp_congestion_control=bbr"
    echo "net.ipv4.tcp_rmem=4096 131072 16777216"
    echo "net.ipv4.tcp_wmem=4096 65536 16777216"
  } > /etc/sysctl.d/99-vpsforge-vpn.conf 2>/dev/null || true
  sysctl -q -w net.ipv4.tcp_congestion_control=bbr >/dev/null 2>&1 || true
  sysctl -q -w net.ipv4.tcp_rmem="4096 131072 16777216" >/dev/null 2>&1 || true
  sysctl -q -w net.ipv4.tcp_wmem="4096 65536 16777216" >/dev/null 2>&1 || true
fi
# count what was used so far: restarting Xray clears its counters
if [ -f check.sh ]; then sh check.sh collect >/dev/null 2>&1 || true; fi
clients=""
tls_clients=""
hy_users=""
while IFS='|' read -r name id mode f4 f5 limit expires state; do
  [ -n "$id" ] || continue
  [ -z "$state" ] || [ "$state" = "on" ] || continue   # over its data limit or out of days
  c="{\"id\":\"$id\",\"flow\":\"xtls-rprx-vision\",\"email\":\"$name\",\"level\":0}"
  if [ -z "$clients" ]; then clients="$c"; else clients="$clients,$c"; fi
  t="{\"id\":\"$id\",\"email\":\"$name\",\"level\":0}"   # the TLS inbound has no flow: apps connect to it without one
  if [ -z "$tls_clients" ]; then tls_clients="$t"; else tls_clients="$tls_clients,$t"; fi
  hy_users="$hy_users$name|$id
"
done < devices.txt
priv=$(cat server.key)
sid=$(cat short.id)
cat > config.new.json <<EOC
{
  "log": {"loglevel": "warning"},
  "stats": {},
  "api": {"tag": "api", "services": ["StatsService", "HandlerService"]},
  "policy": {"levels": {"0": {"statsUserUplink": true, "statsUserDownlink": true}}},
  "inbounds": [
    {"tag": "vless-in", "listen": "0.0.0.0", "port": $PORT, "protocol": "vless",
     "settings": {"clients": [$clients], "decryption": "none"},
     "streamSettings": {"network": "tcp", "security": "reality",
       "realitySettings": {"dest": "$SNI:443", "serverNames": ["$SNI"],
         "privateKey": "$priv", "shortIds": ["$sid"]}},
     "sniffing": {"enabled": false}},
    {"tag": "vless-tls-in", "listen": "0.0.0.0", "port": $TLS_PORT, "protocol": "vless",
     "settings": {"clients": [$tls_clients], "decryption": "none"},
     "streamSettings": {"network": "tcp", "security": "tls",
       "tlsSettings": {"alpn": ["http/1.1"],
         "certificates": [{"certificateFile": "$D/tls.crt", "keyFile": "$D/tls.key"}]}},
     "sniffing": {"enabled": false}},
    {"tag": "api", "listen": "127.0.0.1", "port": $API, "protocol": "dokodemo-door",
     "settings": {"address": "127.0.0.1"}}
  ],
  "outbounds": [{"protocol": "freedom", "tag": "direct", "settings": {"domainStrategy": "UseIPv4"}}, {"protocol": "blackhole", "tag": "block"}],
  "dns": {"servers": ["8.8.8.8", "1.1.1.1"], "queryStrategy": "UseIPv4"},
  "routing": {"domainStrategy": "IPIfNonMatch", "rules": [
    {"type": "field", "inboundTag": ["api"], "outboundTag": "api"},
    {"type": "field", "outboundTag": "block", "ip": ["0.0.0.0/8", "10.0.0.0/8", "100.64.0.0/10", "127.0.0.0/8", "169.254.0.0/16", "172.16.0.0/12", "192.168.0.0/16", "::1/128", "fc00::/7", "fe80::/10"$blk]}]}
}
EOC
out=$(/usr/local/bin/xray run -test -c config.new.json 2>&1) || { echo "$out" | tail -3; rm -f config.new.json; exit 1; }
mv -f config.new.json config.json
# Xray clients as "tag name id kind" lines (kind flow = Reality, noflow = TLS), enabled devices only
: > clients.new
while IFS='|' read -r name id mode f4 f5 limit expires state; do
  [ -n "$id" ] || continue
  [ -z "$state" ] || [ "$state" = "on" ] || continue
  echo "vless-in $name $id flow" >> clients.new
  echo "vless-tls-in $name $id noflow" >> clients.new
done < devices.txt
sig="$PORT|$SNI|$TLS_PORT|$API|$priv|$sid|$blk"
xray_up=0
for c in /proc/[0-9]*/comm; do
  read -r x < "$c" 2>/dev/null && [ "$x" = "xray" ] && xray_up=1 && break
done
# Hot path: only devices changed and Xray keeps the same keys and ports, so its users are added and
# removed through the Xray API and the running connections stay up. Any failure falls back to a restart.
hot_ok=0
if [ -f xray.sig ] && [ -f clients.prev ] && [ "$(cat xray.sig)" = "$sig" ] && [ "$xray_up" = 1 ]; then
  hot_ok=1
  sort clients.prev > clients.prev.s; sort clients.new > clients.new.s
  comm -23 clients.prev.s clients.new.s > clients.del
  comm -13 clients.prev.s clients.new.s > clients.add
  # remove the users that are gone first, then add the new ones
  while [ "$hot_ok" = 1 ] && read -r tag name id kind; do
    [ -n "$tag" ] || continue
    /usr/local/bin/xray api rmu --server=127.0.0.1:$API -tag="$tag" "$name" >/dev/null 2>&1 || hot_ok=0
  done < clients.del
  while [ "$hot_ok" = 1 ] && read -r tag name id kind; do
    [ -n "$tag" ] || continue
    if [ "$kind" = flow ]; then fl=',"flow":"xtls-rprx-vision"'; else fl=''; fi
    if [ "$tag" = "vless-in" ]; then p=$PORT; else p=$TLS_PORT; fi
    printf '{"inbounds":[{"tag":"%s","listen":"0.0.0.0","port":%s,"protocol":"vless","settings":{"clients":[{"id":"%s"%s,"email":"%s","level":0}],"decryption":"none"}}]}\n' "$tag" "$p" "$id" "$fl" "$name" > add.json
    /usr/local/bin/xray api adu --server=127.0.0.1:$API add.json >/dev/null 2>&1 || hot_ok=0
  done < clients.add
  rm -f add.json clients.prev.s clients.new.s clients.add clients.del
fi
if [ "$hot_ok" = 1 ]; then cp -f clients.new clients.prev; fi
if [ "$hot_ok" != 1 ]; then
# Xray service (VLESS+Reality and VLESS+TLS)
if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
  if [ ! -f /etc/systemd/system/vpsforge-vpn.service ]; then
    {
      echo "[Unit]"
      echo "Description=VPSForge VPN (Xray)"
      echo "After=network-online.target"
      echo "[Service]"
      echo "ExecStart=/usr/local/bin/xray run -c $D/config.json"
      echo "Restart=on-failure"
      echo "LimitNOFILE=1048576"
      echo "[Install]"
      echo "WantedBy=multi-user.target"
    } > /etc/systemd/system/vpsforge-vpn.service
    systemctl daemon-reload
    systemctl enable vpsforge-vpn >/dev/null 2>&1
  fi
  systemctl restart vpsforge-vpn
elif command -v rc-service >/dev/null 2>&1; then
  if [ ! -f /etc/init.d/vpsforge-vpn ]; then
    {
      echo "#!/sbin/openrc-run"
      echo "command=/usr/local/bin/xray"
      echo "command_args=\"run -c $D/config.json\""
      echo "supervisor=supervise-daemon"
    } > /etc/init.d/vpsforge-vpn
    chmod 755 /etc/init.d/vpsforge-vpn
    rc-update add vpsforge-vpn default >/dev/null 2>&1 || true
  fi
  rc-service vpsforge-vpn restart >/dev/null 2>&1 || rc-service vpsforge-vpn start
else
  pkill -x xray 2>/dev/null || true
  nohup /usr/local/bin/xray run -c "$D/config.json" >/dev/null 2>&1 &
fi
# remember what Xray runs with, so the next change can use the hot path
echo "$sig" > xray.sig
cp -f clients.new clients.prev
fi
# WireGuard: its own interface and service, run before Hysteria2 (which may exit early below).
# Only for a VPN that has a WireGuard port; a problem here never stops Xray or Hysteria2.
if [ -n "${WG_PORT:-}" ] && [ -f wg_apply.sh ]; then
  sh wg_apply.sh || echo "WARNING: WireGuard did not start (Xray is running)." >&2
fi
# AmneziaWG: userspace awg0 interface and service; a problem here never stops Xray, WireGuard or Hysteria2.
if [ -n "${AWG_PORT:-}" ] && [ -f awg_apply.sh ]; then
  sh awg_apply.sh || echo "WARNING: AmneziaWG did not start (Xray is running)." >&2
fi
# sing-box (Reality and TLS+Vision for routers): its own service; a problem here never stops the other protocols.
if { [ -n "${SB_PORT:-}" ] || [ -n "${SBTLS_PORT:-}" ]; } && [ -f sb_apply.sh ]; then
  sh sb_apply.sh || echo "WARNING: sing-box did not start (Xray is running)." >&2
fi
# Hysteria2: its own service, so a problem here never stops Xray. A problem is only reported.
if [ -z "$hy_users" ]; then
  # no device is on: Hysteria2 refuses an empty user list, so it is simply stopped
  if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then systemctl stop vpsforge-hy2 >/dev/null 2>&1 || true
  elif command -v rc-service >/dev/null 2>&1; then rc-service vpsforge-hy2 stop >/dev/null 2>&1 || true
  else pkill -x hysteria 2>/dev/null || true; fi
  exit 0
fi
{
  echo "listen: :$HY_PORT"
  echo "tls:"
  echo "  cert: $D/hy.crt"
  echo "  key: $D/hy.key"
  echo "auth:"
  echo "  type: command"
  echo "  command: $D/hy_auth.sh"
  echo "masquerade:"
  echo "  type: proxy"
  echo "  proxy:"
  echo "    url: $HY_MASQ"
  echo "    rewriteHost: true"
  # like Xray: VPN users reach the internet only, never this server, its public address, the other VPSs or the cloud metadata service
  # BBR instead of Brutal: the server ignores the bandwidth the client asks for (measured on a router: Brutal 2-4 Mbps, BBR 15)
  echo "ignoreClientBandwidth: true"
  # 8.8.8.8 first: 1.1.1.1 times out from some clouds (Oracle Jeddah, measured 2026-12-07), which made every new connection wait 5 s
  echo "resolver:"
  echo "  type: udp"
  echo "  udp:"
  echo "    addr: 8.8.8.8:53"
  echo "    timeout: 4s"
  echo "acl:"
  echo "  inline:"
  for net in 0.0.0.0/8 10.0.0.0/8 100.64.0.0/10 127.0.0.0/8 169.254.0.0/16 172.16.0.0/12 192.168.0.0/16 ::1/128 fc00::/7 fe80::/10; do
    echo "    - reject($net)"
  done
  while read -r bip; do
    [ -n "$bip" ] && echo "    - reject($bip)"
  done < blocked_ips.txt
  echo "    - direct(all)"
} > hy.yaml.new
# Hysteria2 login: apps send either "<uuid>" or "<name>:<uuid>" (v2rayNG and the official
# client differ), so a small script accepts both. It prints the device name (used as its id).
printf '%s' "$hy_users" > hy_users.new
mv -f hy_users.new hy_users.txt
cat > hy_auth.sh.new <<'EOA'
#!/bin/sh
# called by Hysteria2 as: hy_auth.sh <client_addr> <auth> <tx>; exit 0 = allowed
a=$(printf '%s' "$2" | sed 's/%3[Aa]/:/g')
id=${a##*:}
[ -n "$id" ] || exit 1
name=$(awk -F'|' -v id="$id" '$2 == id { print $1; exit }' "$(dirname "$0")/hy_users.txt")
[ -n "$name" ] || exit 1
case "$a" in *:*) [ "${a%:*}" = "$name" ] || exit 1;; esac
echo "$name"
EOA
chmod 755 hy_auth.sh.new
mv -f hy_auth.sh.new hy_auth.sh
mv -f hy.yaml.new hy.yaml
hy_ok=1
if [ ! -x /usr/local/bin/hysteria ]; then
  hy_ok=0
elif command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
  # ChaCha20 for every client: without AES in the server's eyes Go picks it. Hysteria's client offers AES first even on a
  # CPU without AES, and on a MT7621 router Go's AES-GCM carries about 10 Mbit/s per core against 43 for ChaCha20
  # (Hysteria2 measured 5.4 -> 11.7 Mbit/s, 2026-12-22). On the server ChaCha20 is fast (NEON / SSE).
  unit=$(printf '%s\n' "[Unit]" "Description=VPSForge VPN (Hysteria2)" "After=network-online.target" "[Service]" \
    "Environment=GODEBUG=cpu.aes=off,cpu.pmull=off,cpu.pclmulqdq=off" "ExecStart=/usr/local/bin/hysteria server -c $D/hy.yaml" \
    "Restart=on-failure" "LimitNOFILE=1048576" "[Install]" "WantedBy=multi-user.target")
  if [ "$(cat /etc/systemd/system/vpsforge-hy2.service 2>/dev/null)" != "$unit" ]; then
    printf '%s\n' "$unit" > /etc/systemd/system/vpsforge-hy2.service
    systemctl daemon-reload
    systemctl enable vpsforge-hy2 >/dev/null 2>&1
  fi
  systemctl restart vpsforge-hy2 || hy_ok=0
elif command -v rc-service >/dev/null 2>&1; then
  svc=$(printf '%s\n' "#!/sbin/openrc-run" "command=/usr/local/bin/hysteria" "command_args=\"server -c $D/hy.yaml\"" \
    "supervisor=supervise-daemon" "export GODEBUG=cpu.aes=off,cpu.pmull=off,cpu.pclmulqdq=off")
  if [ "$(cat /etc/init.d/vpsforge-hy2 2>/dev/null)" != "$svc" ]; then
    printf '%s\n' "$svc" > /etc/init.d/vpsforge-hy2
    chmod 755 /etc/init.d/vpsforge-hy2
    rc-update add vpsforge-hy2 default >/dev/null 2>&1 || true
  fi
  rc-service vpsforge-hy2 restart >/dev/null 2>&1 || rc-service vpsforge-hy2 start >/dev/null 2>&1 || hy_ok=0
else
  pkill -x hysteria 2>/dev/null || true
  GODEBUG=cpu.aes=off,cpu.pmull=off,cpu.pclmulqdq=off nohup /usr/local/bin/hysteria server -c "$D/hy.yaml" >/dev/null 2>&1 &
fi
[ "$hy_ok" = 1 ] || echo "WARNING: Hysteria2 did not start (Xray is running)." >&2
EOF_APPLY
}
