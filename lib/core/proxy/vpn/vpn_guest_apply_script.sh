#!/bin/bash
# Print the script that lives inside the VPS (/etc/vpsforge-vpn/apply.sh).
# It builds Xray's config.json (VLESS+Reality and VLESS+TLS inbounds) and Hysteria2's hy.yaml from
# devices.txt (devices that are switched off are left out of every protocol), checks the Xray config,
# and (re)starts the vpsforge-vpn (Xray) and vpsforge-hy2 (Hysteria2) services, which also start
# again after a reboot. A failing config never takes down the service that already works.
# Run inside the VPS with:
#   PORT=<8443> SNI=<site> API=<10085> TLS_PORT=<18443> HY_PORT=<18444> HY_MASQ=<url> [HY_API WG_PORT AWG_PORT SB_PORT SBTLS_PORT] sh apply.sh
vpn_guest_apply_script() {
  cat <<'EOF_APPLY'
#!/bin/sh
set -e
D=/etc/vpsforge-vpn
cd "$D"
umask 077
# One run at a time: the check and a change from the host write the same files. What it starts must not keep the lock (8>&-).
exec 8>apply.lock
if command -v flock >/dev/null 2>&1; then flock -w 120 8 || true; fi
# The settings come from the server (vpn_guest_apply). They are saved here, so a run started from
# inside the VPS (check.sh switching a device off) builds exactly the same configs.
if [ -n "${PORT:-}" ] && [ -n "${TLS_PORT:-}" ] && [ -n "${HY_PORT:-}" ] && [ -n "${HY_MASQ:-}" ]; then
  # this server's public address: kept from the last run when this one did not get it
  [ -n "${HOST_IP:-}" ] || HOST_IP=$(sed -n "s/^HOST_IP='\(.*\)'\$/\1/p" apply.env 2>/dev/null || true)
  [ -n "${HY_API:-}" ] || HY_API=$(sed -n "s/^HY_API='\(.*\)'\$/\1/p" apply.env 2>/dev/null || true)
  HY_API=${HY_API:-10086}
  {
    echo "HOST_IP='${HOST_IP:-}'"
    echo "PORT='$PORT'"
    echo "SNI='$SNI'"
    echo "API='$API'"
    echo "TLS_PORT='$TLS_PORT'"
    echo "HY_PORT='$HY_PORT'"
    echo "HY_API='$HY_API'"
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
HY_API=${HY_API:-10086}
XRAY=$(command -v xray 2>/dev/null || echo /usr/local/bin/xray)
HY=$(command -v hysteria 2>/dev/null || echo /usr/local/bin/hysteria)
for v in PORT SNI API TLS_PORT HY_PORT HY_MASQ; do
  eval "val=\${$v:-}"
  [ -n "$val" ] || { echo "ERROR: VPN setting $v is missing; nothing was changed." >&2; exit 1; }
done
touch devices.txt
# Who serves plain VLESS+TLS: sing-box when it is here, else Xray. Xray sends 8 KB pieces and sing-box 16 KB ones; every piece
# costs a small router the same work, so with sing-box a router downloads about a third more. A sing-box that did not start with
# this port is noted in tls_sb_failed, and Xray keeps the port until sing-box or its script changes.
tls_by=xray
if { [ -n "${SB_PORT:-}" ] || [ -n "${SBTLS_PORT:-}" ]; } && [ -f sb_apply.sh ] && [ -x /usr/local/bin/sing-box ]; then
  sb_now=$(cat sb_apply.sh /usr/local/bin/sing-box | cksum)
  [ "$(cat tls_sb_failed 2>/dev/null)" = "$sb_now" ] || tls_by=sb
fi
echo "$tls_by" > tls_by.new
mv -f tls_by.new tls_by
# Addresses VPN users must never reach, besides the private ranges every protocol rejects: this server's public
# address, the gateway (the host's bridge address) and this VPS's own addresses. One per line; Xray, Hysteria2,
# sing-box, WireGuard and AmneziaWG all read this file (so does the start after a reboot). Addresses inside the private
# ranges are left out, they are rejected anyway: a tunnel or Docker address that came, went or only changed its place in
# the list (wg0 and awg0 after a reboot) would be a new configuration, and the next device change would cut everyone.
{
  [ -z "${HOST_IP:-}" ] || echo "$HOST_IP"
  ip -4 route show default 2>/dev/null | awk '{ print $3; exit }'
  ip -4 -o addr show scope global 2>/dev/null | awk '{ sub("/.*", "", $4); print $4 }'
} | awk -F. '
  $1 == 0 || $1 == 10 || $1 == 127 || ($1 == 100 && $2 >= 64 && $2 <= 127) || ($1 == 169 && $2 == 254) \
    || ($1 == 172 && $2 >= 16 && $2 <= 31) || ($1 == 192 && $2 == 168) { next }
  NF && !seen[$0]++' | sort > blocked_ips.txt
blk=""
while read -r bip; do
  [ -n "$bip" ] || continue
  blk="$blk, \"$bip\""
done < blocked_ips.txt
# TCP tuning of this VPS. It has its own network namespace, which does not inherit the server's values (_apply_host_net_sysctl):
# Xray, Hysteria2 and sing-box run in here, so what they need is set here too. BBR with bigger buffers; no slow start after
# a pause, MTU probing, TCP Fast Open, faster reuse of closed connections and longer accept queues (raised only). Settings
# the kernel refuses (BBR not loaded on the host, a read-only value) are skipped. Saved in sysctl.d so a reboot keeps them.
# A download its owner has paused holds what the kernel lets it: up to 16 MB received and as much to send. A hundred of them
# from one customer passed the limit for all of the host's TCP connections (336 MB), and the kernel then slowed every
# connection of every customer to 85 KB/s. So at most 3 MB received (still 120 Mbit/s for one connection 200 ms away) and
# 256 KB waiting to be sent, on top of what is on its way: 100 paused ones take 280 MB less (tried with 3 MB).
mkdir -p /etc/sysctl.d 2>/dev/null || true
{
  if grep -qw bbr /proc/sys/net/ipv4/tcp_available_congestion_control 2>/dev/null; then
    echo "net.ipv4.tcp_congestion_control=bbr"
    echo "net.ipv4.tcp_rmem=4096 131072 3145728"
    echo "net.ipv4.tcp_wmem=4096 65536 16777216"
    echo "net.ipv4.tcp_notsent_lowat=262144"
  fi
  echo "net.ipv4.tcp_slow_start_after_idle=0"
  echo "net.ipv4.tcp_mtu_probing=1"
  echo "net.ipv4.tcp_fastopen=3"
  echo "net.ipv4.tcp_tw_reuse=1"
  echo "net.ipv4.tcp_fin_timeout=15"
  for kv in net.core.somaxconn=4096 net.ipv4.tcp_max_syn_backlog=8192; do
    cur=$(sysctl -n "${kv%%=*}" 2>/dev/null || true)
    case "$cur" in ''|*[!0-9]*) continue ;; esac
    if [ "$cur" -gt "${kv#*=}" ]; then echo "${kv%%=*}=$cur"; else echo "$kv"; fi
  done
} > /etc/sysctl.d/99-vpsforge-vpn.conf 2>/dev/null || true
if [ -f /etc/sysctl.d/99-vpsforge-vpn.conf ]; then
  while read -r kv; do sysctl -q -w "$kv" >/dev/null 2>&1 || true; done < /etc/sysctl.d/99-vpsforge-vpn.conf
fi
# count what was used so far: restarting Xray or Hysteria2 clears their counters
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
tls_in=""
if [ "$tls_by" = xray ]; then
  tls_in="{\"tag\": \"vless-tls-in\", \"listen\": \"0.0.0.0\", \"port\": $TLS_PORT, \"protocol\": \"vless\",
     \"settings\": {\"clients\": [$tls_clients], \"decryption\": \"none\"},
     \"streamSettings\": {\"network\": \"tcp\", \"security\": \"tls\",
       \"tlsSettings\": {\"alpn\": [\"http/1.1\"],
         \"certificates\": [{\"certificateFile\": \"$D/tls.crt\", \"keyFile\": \"$D/tls.key\"}]}},
     \"sniffing\": {\"enabled\": false}},"
fi
cat > config.new.json <<EOC
{
  "log": {"loglevel": "warning"},
  "stats": {},
  "api": {"tag": "api", "services": ["StatsService", "HandlerService"]},
  "policy": {"levels": {"0": {"statsUserUplink": true, "statsUserDownlink": true, "statsUserOnline": true}}},
  "inbounds": [
    {"tag": "vless-in", "listen": "0.0.0.0", "port": $PORT, "protocol": "vless",
     "settings": {"clients": [$clients], "decryption": "none"},
     "streamSettings": {"network": "tcp", "security": "reality",
       "realitySettings": {"dest": "$SNI:443", "serverNames": ["$SNI"],
         "privateKey": "$priv", "shortIds": ["$sid"]}},
     "sniffing": {"enabled": false}},
    $tls_in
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
out=$("$XRAY" run -test -c config.new.json 2>&1) || { echo "$out" | tail -3; rm -f config.new.json; exit 1; }
mv -f config.new.json config.json
# Xray clients as "tag name id kind" lines (kind flow = Reality, noflow = TLS), enabled devices only
: > clients.new
while IFS='|' read -r name id mode f4 f5 limit expires state; do
  [ -n "$id" ] || continue
  [ -z "$state" ] || [ "$state" = "on" ] || continue
  echo "vless-in $name $id flow" >> clients.new
  [ "$tls_by" != xray ] || echo "vless-tls-in $name $id noflow" >> clients.new
done < devices.txt
# Xray's service. It is part of what Xray runs with, like its version: a new one of either restarts Xray once.
xray_file="" xray_unit=""
if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
  xray_file=/etc/systemd/system/vpsforge-vpn.service
  xray_unit=$(printf '%s\n' "[Unit]" "Description=VPSForge VPN (Xray)" "After=network-online.target" "[Service]" \
    "ExecStart=/usr/local/bin/xray run -c $D/config.json" "Restart=on-failure" "LimitNOFILE=1048576" "[Install]" "WantedBy=multi-user.target")
elif command -v rc-service >/dev/null 2>&1; then
  xray_file=/etc/init.d/vpsforge-vpn
  xray_unit=$(printf '%s\n' "#!/sbin/openrc-run" "command=/usr/local/bin/xray" "command_args=\"run -c $D/config.json\"" "supervisor=supervise-daemon")
fi
sig="online|$PORT|$SNI|$TLS_PORT|$tls_by|$API|$priv|$sid|$blk|$("$XRAY" version 2>/dev/null | head -n 1)|$(cksum tls.crt 2>/dev/null || true)|$xray_unit"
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
    "$XRAY" api rmu --server=127.0.0.1:$API -tag="$tag" "$name" >/dev/null 2>&1 || hot_ok=0
  done < clients.del
  # Xray (v26.11.9) refuses a removed user's new connections but keeps the open ones going: a device that was removed or is
  # over its limit would finish a long download, uncounted. Close them (by the client's address, on Xray's two ports; another
  # device behind the same address just connects again). If one is still there after 5 looks, Xray is restarted.
  cut=""
  [ "$hot_ok" != 1 ] || cut=$(awk '!s[$2]++ { print $2 }' clients.del)
  for _try in 1 2 3 4 5; do
    again=""
    for name in $cut; do
      if on=$("$XRAY" api statsonlineiplist --server=127.0.0.1:$API -email "$name" 2>&1); then
        ips=$(printf '%s\n' "$on" | sed -n 's/^ *"\([0-9][0-9.]*\)": *[0-9][0-9]*,* *$/\1/p')
        [ -n "$ips" ] || continue
        for ip in $ips; do
          for p in "$PORT" "$TLS_PORT"; do ss -K dst "$ip" sport = ":$p" >/dev/null 2>&1 || true; done
        done
      else
        case "$on" in *"not found"*) continue ;; esac   # it never connected
      fi
      again="$again $name"
    done
    cut="$again"
    [ -n "$cut" ] || break
    sleep 1
  done
  [ -z "$cut" ] || hot_ok=0
  while [ "$hot_ok" = 1 ] && read -r tag name id kind; do
    [ -n "$tag" ] || continue
    if [ "$kind" = flow ]; then fl=',"flow":"xtls-rprx-vision"'; else fl=''; fi
    if [ "$tag" = "vless-in" ]; then p=$PORT; else p=$TLS_PORT; fi
    printf '{"inbounds":[{"tag":"%s","listen":"0.0.0.0","port":%s,"protocol":"vless","settings":{"clients":[{"id":"%s"%s,"email":"%s","level":0}],"decryption":"none"}}]}\n' "$tag" "$p" "$id" "$fl" "$name" > add.json
    "$XRAY" api adu --server=127.0.0.1:$API add.json >/dev/null 2>&1 || hot_ok=0
  done < clients.add
  rm -f add.json clients.prev.s clients.new.s clients.add clients.del
fi
if [ "$hot_ok" = 1 ]; then cp -f clients.new clients.prev; fi
if [ "$hot_ok" != 1 ]; then
# Xray service (VLESS+Reality and VLESS+TLS)
if [ -n "$xray_file" ]; then
  xray_old=$(cat "$xray_file" 2>/dev/null || true)
  # a new service file that does not start goes back to the one from before (the second turn)
  for unit in "$xray_unit" "$xray_old"; do
    [ "$(cat "$xray_file" 2>/dev/null)" = "$unit" ] || ( umask 022; printf '%s\n' "$unit" > "$xray_file" )
    xray_ok=1
    case "$xray_file" in
      *.service)
        systemctl daemon-reload; systemctl enable vpsforge-vpn >/dev/null 2>&1 || true
        # a program or file that crashed 5 times in 10 s has used up systemd's starts: the good one would be refused too
        systemctl reset-failed vpsforge-vpn >/dev/null 2>&1 || true
        systemctl restart vpsforge-vpn || xray_ok=0 ;;
      *)
        chmod 755 "$xray_file"; rc-update add vpsforge-vpn default >/dev/null 2>&1 || true
        rc-service vpsforge-vpn restart 8>&- >/dev/null 2>&1 || rc-service vpsforge-vpn start 8>&- || xray_ok=0 ;;
    esac
    if [ "$unit" = "$xray_old" ] || [ -z "$xray_old" ]; then [ "$xray_ok" = 1 ] || exit 1; break; fi
    sleep 2
    case "$xray_file" in
      *.service) systemctl is-active --quiet vpsforge-vpn || xray_ok=0 ;;
      *) rc-service vpsforge-vpn status >/dev/null 2>&1 || xray_ok=0 ;;
    esac
    [ "$xray_ok" = 0 ] || break
    echo "WARNING: Xray does not start with the new service file; back to the old one." >&2
  done
else
  pkill -x xray 2>/dev/null || true
  nohup "$XRAY" run -c "$D/config.json" >/dev/null 2>&1 8>&- &
fi
# remember what Xray runs with, so the next change can use the hot path
echo "$sig" > xray.sig
cp -f clients.new clients.prev
fi
# WireGuard: its own interface and service, run before Hysteria2 (which may exit early below).
# Only for a VPN that has a WireGuard port; a problem here never stops Xray or Hysteria2.
if [ -n "${WG_PORT:-}" ] && [ -f wg_apply.sh ]; then
  sh wg_apply.sh 8>&- || echo "WARNING: WireGuard did not start (Xray is running)." >&2
fi
# AmneziaWG: userspace awg0 interface and service; a problem here never stops Xray, WireGuard or Hysteria2.
if [ -n "${AWG_PORT:-}" ] && [ -f awg_apply.sh ]; then
  sh awg_apply.sh 8>&- || echo "WARNING: AmneziaWG did not start (Xray is running)." >&2
fi
# sing-box (Reality and TLS+Vision for routers): its own service; a problem here never stops the other protocols.
if { [ -n "${SB_PORT:-}" ] || [ -n "${SBTLS_PORT:-}" ]; } && [ -f sb_apply.sh ]; then
  sb_ok=1
  sh sb_apply.sh 8>&- || sb_ok=0
  # sing-box took plain TLS over: it must really be listening there
  if [ "$sb_ok" = 1 ] && [ "$tls_by" = sb ] && [ -n "$clients" ] && command -v ss >/dev/null 2>&1; then
    sb_ok=0
    for _try in 1 2 3 4 5 6 7 8 9 10; do
      case "$(ss -ltn "sport = :$TLS_PORT" 2>/dev/null)" in *LISTEN*) sb_ok=1; break ;; esac
      sleep 1
    done
  fi
  if [ "$sb_ok" = 0 ]; then
    echo "WARNING: sing-box did not start (Xray is running)." >&2
    # plain TLS goes back to Xray: once more from the top, now that the note is there
    if [ "$tls_by" = sb ]; then
      echo "$sb_now" > tls_sb_failed
      exec 8>&-
      exec sh "$D/apply.sh"
    fi
  fi
fi
# Hysteria2: its own service, so a problem here never stops Xray. A problem is only reported.
if [ -z "$hy_users" ]; then
  # no device is on: Hysteria2 refuses an empty user list, so it is simply stopped
  : > hy_users.txt
  : > hy_users.prev
  rm -f hy.sig
  if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then systemctl stop vpsforge-hy2 >/dev/null 2>&1 || true
  elif command -v rc-service >/dev/null 2>&1; then rc-service vpsforge-hy2 stop >/dev/null 2>&1 || true
  else pkill -x hysteria 2>/dev/null || true; fi
  exit 0
fi
# Traffic Stats API secret: generated once into a mode 600 file and never printed
if [ ! -s hy_api.secret ]; then
  head -c 24 /dev/urandom | od -An -tx1 | tr -d ' \t\r\n' > hy_api.secret.new
  chmod 600 hy_api.secret.new
  mv -f hy_api.secret.new hy_api.secret
else
  chmod 600 hy_api.secret
fi
hy_secret=$(cat hy_api.secret 2>/dev/null || true)
{
  echo "listen: :$HY_PORT"
  echo "tls:"
  echo "  cert: $D/hy.crt"
  echo "  key: $D/hy.key"
  echo "auth:"
  echo "  type: command"
  echo "  command: $D/hy_auth.sh"
  echo "trafficStats:"
  echo "  listen: 127.0.0.1:$HY_API"
  echo "  secret: \"$hy_secret\""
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
# Devices removed, switched off or with a new id are kicked via the API after hy_users.txt is written.
printf '%s' "$hy_users" > hy_users.new
kick_json=""
hy_old=""
if [ -f hy_users.prev ]; then hy_old=hy_users.prev
elif [ -f hy_users.txt ]; then hy_old=hy_users.txt; fi
if [ -n "$hy_old" ]; then
  kick_json=$(awk -F'|' '
    FILENAME == "hy_users.new" { if ($1 != "") cur[$1] = $2; next }
    $1 != "" && (!($1 in cur) || cur[$1] != $2) && !seen[$1]++ {
      out = (out == "" ? "\"" $1 "\"" : out ",\"" $1 "\"")
    }
    END { if (out != "") printf "[%s]", out }
  ' hy_users.new "$hy_old")
fi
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
hy_need_restart=0
hy_mode=nohup
hy_unit=nohup
if [ ! -x "$HY" ]; then
  hy_ok=0
elif command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
  hy_mode=systemd
  # ChaCha20 for every client: without AES in the server's eyes Go picks it. Hysteria's client offers AES first even on a
  # CPU without AES, and on a MT7621 router Go's AES-GCM carries about 10 Mbit/s per core against 43 for ChaCha20
  # (Hysteria2 measured 5.4 -> 11.7 Mbit/s, 2026-12-22). On the server ChaCha20 is fast (NEON / SSE).
  hy_unit=$(printf '%s\n' "[Unit]" "Description=VPSForge VPN (Hysteria2)" "After=network-online.target" "[Service]" \
    "Environment=GODEBUG=cpu.aes=off,cpu.pmull=off,cpu.pclmulqdq=off" "ExecStart=/usr/local/bin/hysteria server -c $D/hy.yaml" \
    "Restart=on-failure" "LimitNOFILE=1048576" "[Install]" "WantedBy=multi-user.target")
  if [ "$(cat /etc/systemd/system/vpsforge-hy2.service 2>/dev/null)" != "$hy_unit" ]; then
    printf '%s\n' "$hy_unit" > /etc/systemd/system/vpsforge-hy2.service
    chmod 644 /etc/systemd/system/vpsforge-hy2.service 2>/dev/null || true
    systemctl daemon-reload || hy_ok=0
    systemctl enable vpsforge-hy2 >/dev/null 2>&1 || true
    hy_need_restart=1
  fi
  systemctl is-active --quiet vpsforge-hy2 || hy_need_restart=1
elif command -v rc-service >/dev/null 2>&1; then
  hy_mode=openrc
  hy_unit=$(printf '%s\n' "#!/sbin/openrc-run" "command=/usr/local/bin/hysteria" "command_args=\"server -c $D/hy.yaml\"" \
    "supervisor=supervise-daemon" "export GODEBUG=cpu.aes=off,cpu.pmull=off,cpu.pclmulqdq=off")
  if [ "$(cat /etc/init.d/vpsforge-hy2 2>/dev/null)" != "$hy_unit" ]; then
    printf '%s\n' "$hy_unit" > /etc/init.d/vpsforge-hy2
    chmod 755 /etc/init.d/vpsforge-hy2
    rc-update add vpsforge-hy2 default >/dev/null 2>&1 || true
    hy_need_restart=1
  fi
  rc-service vpsforge-hy2 status >/dev/null 2>&1 || hy_need_restart=1
else
  hy_up=0
  for c in /proc/[0-9]*/comm; do
    if read -r x < "$c" 2>/dev/null && [ "$x" = "hysteria" ]; then hy_up=1; break; fi
  done
  [ "$hy_up" = 1 ] || hy_need_restart=1
fi
if [ "$hy_ok" = 1 ]; then
  hy_sig=$(
    {
      printf 'mode:%s\n%s\n' "$hy_mode" "$hy_unit"
      for _f in hy.yaml "$HY" hy.crt hy.key; do
        printf 'file:%s\n' "$_f"
        if [ -r "$_f" ]; then sha256sum "$_f" | awk '{ print $1 }'; else echo missing; fi
      done
    } | sha256sum | awk '{ print $1 }'
  )
  [ -f hy.sig ] && [ "$(cat hy.sig 2>/dev/null)" = "$hy_sig" ] || hy_need_restart=1
  if [ "$hy_need_restart" = 0 ] && [ -n "$kick_json" ]; then
    if [ -z "$hy_secret" ] || ! curl -fsS --max-time 5 -X POST \
      -H "Authorization: $hy_secret" -H "Content-Type: application/json" \
      -d "$kick_json" "http://127.0.0.1:$HY_API/kick" >/dev/null 2>&1; then
      hy_need_restart=1
    fi
  fi
  if [ "$hy_need_restart" = 1 ]; then
    case "$hy_mode" in
      systemd)
        systemctl reset-failed vpsforge-hy2 >/dev/null 2>&1 || true
        systemctl restart vpsforge-hy2 || hy_ok=0 ;;
      openrc) rc-service vpsforge-hy2 restart 8>&- >/dev/null 2>&1 || rc-service vpsforge-hy2 start 8>&- >/dev/null 2>&1 || hy_ok=0 ;;
      nohup)
        pkill -x hysteria 2>/dev/null && sleep 1 || true
        GODEBUG=cpu.aes=off,cpu.pmull=off,cpu.pclmulqdq=off nohup "$HY" server -c "$D/hy.yaml" >/dev/null 2>&1 8>&- &
        ;;
    esac
  fi
fi
if [ "$hy_ok" = 1 ]; then
  printf '%s\n' "$hy_sig" > hy.sig.new && mv -f hy.sig.new hy.sig
  cp -f hy_users.txt hy_users.prev
else
  rm -f hy.sig
  echo "WARNING: Hysteria2 did not start (Xray is running)." >&2
fi
EOF_APPLY
}
