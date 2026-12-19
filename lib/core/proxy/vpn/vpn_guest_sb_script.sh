#!/bin/bash
# Print the sing-box script that lives inside the VPS (/etc/vpsforge-vpn/sb_apply.sh).
# It builds sing-box's sb.json from devices.txt: one VLESS inbound on SB_PORT whose users are the enabled
# devices (the same UUIDs, flow xtls-rprx-vision), with Reality using the SAME private key, short id and
# SNI (handshake server = SNI:443) as Xray's Reality, so a device's pbk/sid/sni work on both ports.
# Usage counting: sing-box is built without v2ray_api, and its clash_api only lists connections that are
# still open (the bytes of a connection that closed between two checks are lost), so it cannot count
# per device. Instead every device gets its own "direct" outbound with routing_mark BASE+n (route rule
# auth_user -> outbound); iptables counters in the mangle table (chain VPSF_SB, one rule per mark, outgoing
# packets by the socket mark and returning packets through a restored connmark) give exact bytes
# per device, and sb_collect.sh adds them to usage.txt. A device that is off is simply not in the config.
# Like Xray and Hysteria2, VPN users reach the internet only: private and link-local addresses are rejected
# (destination names are resolved first so a name that points to a private address is refused too).
# TLS+Vision (for routers): when SBTLS_PORT is set, a second VLESS inbound on that port takes the same users
# with flow xtls-rprx-vision over plain TLS, with Xray's self-signed tls.crt/tls.key. It is the TLS link with
# Vision, which Xray's own TLS inbound does not have (Xray spread a router's connections unevenly, sing-box
# did not). Either inbound can be on without the other.
# A failing config never takes down a sing-box that already works. Needs SB_PORT and/or SBTLS_PORT (from apply.env).
#   vpn_guest_sb_script
vpn_guest_sb_script() {
  cat <<'EOF_SB'
#!/bin/sh
PATH="/usr/local/bin:$PATH"
D=/etc/vpsforge-vpn
cd "$D" || exit 1
umask 077
[ -f apply.env ] && . ./apply.env
[ -n "${SB_PORT:-}" ] || [ -n "${SBTLS_PORT:-}" ] || exit 0
[ -x /usr/local/bin/sing-box ] || { echo "WARNING: sing-box is missing." >&2; exit 1; }
BASE=${SB_MARK_BASE:-7700000}
touch devices.txt
# the bytes counted so far go to usage.txt before the counters are rebuilt
[ -f sb_collect.sh ] && sh sb_collect.sh >/dev/null 2>&1 || true
users=""
outs=""
rules=""
: > sb_marks.new
n=0
while IFS='|' read -r name id mode f4 f5 limit expires state; do
  [ -n "$id" ] || continue
  [ -z "$state" ] || [ "$state" = "on" ] || continue
  n=$((n + 1))
  m=$((BASE + n))
  u="{\"name\":\"$name\",\"uuid\":\"$id\",\"flow\":\"xtls-rprx-vision\"}"
  o="{\"type\":\"direct\",\"tag\":\"out-$n\",\"routing_mark\":$m}"
  r="{\"auth_user\":[\"$name\"],\"outbound\":\"out-$n\"}"
  if [ -z "$users" ]; then users="$u"; outs="$o"; rules="$r"; else users="$users,$u"; outs="$outs,$o"; rules="$rules,$r"; fi
  echo "$m|$name" >> sb_marks.new
done < devices.txt
if [ "$n" -eq 0 ]; then
  # no device is on: a VLESS inbound with no users is refused, so sing-box is simply stopped
  if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then systemctl stop vpsforge-singbox >/dev/null 2>&1 || true
  elif command -v rc-service >/dev/null 2>&1; then rc-service vpsforge-singbox stop >/dev/null 2>&1 || true
  else pkill -x sing-box 2>/dev/null || true; fi
  mv -f sb_marks.new sb_marks.txt
  exit 0
fi
ins=""
if [ -n "${SB_PORT:-}" ]; then
  priv=$(cat server.key)
  sid=$(cat short.id)
  ins="{\"type\": \"vless\", \"tag\": \"sb-in\", \"listen\": \"0.0.0.0\", \"listen_port\": $SB_PORT,
     \"users\": [$users],
     \"tls\": {\"enabled\": true, \"server_name\": \"$SNI\",
       \"reality\": {\"enabled\": true, \"handshake\": {\"server\": \"$SNI\", \"server_port\": 443},
         \"private_key\": \"$priv\", \"short_id\": [\"$sid\"]}}}"
fi
if [ -n "${SBTLS_PORT:-}" ]; then
  [ -s tls.crt ] && [ -s tls.key ] || { echo "WARNING: tls.crt/tls.key are missing; sing-box TLS+Vision is left out." >&2; SBTLS_PORT=""; }
fi
if [ -n "${SBTLS_PORT:-}" ]; then
  t="{\"type\": \"vless\", \"tag\": \"sb-tls\", \"listen\": \"0.0.0.0\", \"listen_port\": $SBTLS_PORT,
     \"users\": [$users],
     \"tls\": {\"enabled\": true, \"alpn\": [\"http/1.1\"],
       \"certificate_path\": \"$D/tls.crt\", \"key_path\": \"$D/tls.key\"}}"
  if [ -z "$ins" ]; then ins="$t"; else ins="$ins,
    $t"; fi
fi
[ -n "$ins" ] || exit 0
[ -f blocked_ips.txt ] || : > blocked_ips.txt
blk=""
while read -r bip; do
  [ -n "$bip" ] || continue
  blk="$blk, \"$bip\""
done < blocked_ips.txt
cat > sb.json.new <<EOC
{
  "log": {"level": "warn"},
  "inbounds": [
    $ins
  ],
  "outbounds": [$outs, {"type": "direct", "tag": "direct"}],
  "route": {"rules": [
    {"action": "resolve"},
    {"ip_is_private": true, "action": "reject"},
    {"ip_cidr": ["0.0.0.0/8", "100.64.0.0/10", "169.254.0.0/16", "fc00::/7", "fe80::/10"$blk], "action": "reject"},
    $rules], "final": "direct"}
}
EOC
out=$(/usr/local/bin/sing-box check -c sb.json.new 2>&1) || { echo "$out" | tail -3; rm -f sb.json.new sb_marks.new; exit 1; }
mv -f sb_marks.new sb_marks.txt
# traffic counters: one mangle rule per mark (sb_rules.sh, also run before every start, because iptables
# rules are gone after a reboot); both directions of a marked connection are counted
cat > sb_rules.sh <<'EOR'
#!/bin/sh
cd /etc/vpsforge-vpn || exit 0
[ -f sb_marks.txt ] || exit 0
for ipt in iptables ip6tables; do
  command -v $ipt >/dev/null 2>&1 || continue
  $ipt -t mangle -N VPSF_SB 2>/dev/null || $ipt -t mangle -F VPSF_SB 2>/dev/null || continue
  $ipt -t mangle -C OUTPUT -j VPSF_SB 2>/dev/null || $ipt -t mangle -I OUTPUT 1 -j VPSF_SB 2>/dev/null || true
  $ipt -t mangle -C PREROUTING -j VPSF_SB 2>/dev/null || {
    $ipt -t mangle -I PREROUTING 1 -j VPSF_SB 2>/dev/null || true
    $ipt -t mangle -I PREROUTING 1 -m connmark ! --mark 0 -j CONNMARK --restore-mark 2>/dev/null || true
  }
  while IFS='|' read -r m name; do
    $ipt -t mangle -A VPSF_SB -m mark --mark "$m" -j CONNMARK --save-mark 2>/dev/null || true
  done < sb_marks.txt
done
exit 0
EOR
sh sb_rules.sh
# service: restarted only when the config changed (or it is not running)
changed=1
if [ -f sb.json ] && cmp -s sb.json sb.json.new; then changed=0; fi
mv -f sb.json.new sb.json
up=0
for c in /proc/[0-9]*/comm; do
  read -r x < "$c" 2>/dev/null && [ "$x" = "sing-box" ] && up=1 && break
done
if [ "$changed" = 0 ] && [ "$up" = 1 ]; then exit 0; fi
if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
  if [ ! -f /etc/systemd/system/vpsforge-singbox.service ]; then
    {
      echo "[Unit]"
      echo "Description=VPSForge VPN (sing-box Reality and TLS+Vision for routers)"
      echo "After=network-online.target"
      echo "[Service]"
      echo "ExecStartPre=-/bin/sh $D/sb_rules.sh"
      echo "ExecStart=/usr/local/bin/sing-box run -c $D/sb.json"
      echo "Restart=on-failure"
      echo "LimitNOFILE=1048576"
      echo "[Install]"
      echo "WantedBy=multi-user.target"
    } > /etc/systemd/system/vpsforge-singbox.service
    systemctl daemon-reload
    systemctl enable vpsforge-singbox >/dev/null 2>&1
  fi
  systemctl restart vpsforge-singbox || exit 1
elif command -v rc-service >/dev/null 2>&1; then
  if [ ! -f /etc/init.d/vpsforge-singbox ]; then
    {
      echo "#!/sbin/openrc-run"
      echo "command=/usr/local/bin/sing-box"
      echo "command_args=\"run -c $D/sb.json\""
      echo "supervisor=supervise-daemon"
      echo "start_pre() { sh $D/sb_rules.sh; }"
    } > /etc/init.d/vpsforge-singbox
    chmod 755 /etc/init.d/vpsforge-singbox
    rc-update add vpsforge-singbox default >/dev/null 2>&1 || true
  fi
  rc-service vpsforge-singbox restart >/dev/null 2>&1 || rc-service vpsforge-singbox start >/dev/null 2>&1 || exit 1
else
  pkill -x sing-box 2>/dev/null || true
  nohup /usr/local/bin/sing-box run -c "$D/sb.json" >/dev/null 2>&1 &
fi
exit 0
EOF_SB
}
