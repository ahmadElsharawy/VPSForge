#!/bin/bash
# Print the sing-box script that lives inside the VPS (/etc/vpsforge-vpn/sb_apply.sh).
# It builds sing-box's sb.json from devices.txt: one VLESS inbound on SB_PORT whose users are the enabled
# devices (the same UUIDs, flow xtls-rprx-vision), with Reality using the SAME private key, short id and
# SNI (handshake server = SNI:443) as Xray's Reality, so a device's pbk/sid/sni work on both ports.
# Usage counting: sing-box is built without v2ray_api, and its clash_api only lists connections that are
# still open (the bytes of a connection that closed between two checks are lost), so it cannot count
# per device. Instead every user gets its own "direct" outbound with routing_mark BASE+slot (route rule
# auth_user -> outbound); iptables counters in the mangle table (chain VPSF_SB, one rule per device that is
# on, outgoing packets by the socket mark and returning packets through a restored connmark) give exact bytes
# per device, and sb_collect.sh adds them to usage.txt.
# Adding, removing or switching off a device does not restart sing-box (it has no way to change the users
# of a running VLESS inbound, so a restart would cut everyone):
#  - the config holds the devices that are on plus SB_SPARES unused identities (sb_spares.txt); vpn_add_device
#    takes a spare, so the new device is already loaded. The pool is refilled only when sing-box starts anyway.
#  - a user is named "u<slot>" and keeps that slot (sb.users; sb.loaded = what the running sing-box read), and
#    a slot number is never used twice.
#  - a device that is removed or switched off is left out of sb.json at once, and while the running sing-box
#    still has it, iptables rejects everything sent with its mark (chains VPSF_SBB and VPSF_SBI).
#  - a restart happens only when something else changed (ports, SNI, keys, certificate, program, this script),
#    a device that is on is not loaded, sing-box is not running, or the block could not be installed.
# Like Xray and Hysteria2, VPN users reach the internet only: private and link-local addresses are rejected
# (destination names are resolved first so a name that points to a private address is refused too).
# TLS+Vision (for routers): when SBTLS_PORT is set, a second VLESS inbound on that port takes the same users
# with flow xtls-rprx-vision over plain TLS, with Xray's self-signed tls.crt/tls.key. It is the TLS link with
# Vision, which Xray's own TLS inbound does not have (Xray spread a router's connections unevenly, sing-box
# did not). Either inbound can be on without the other.
# Plain TLS (no flow): when apply.sh gave sing-box that port (tls_by = sb), a third inbound on TLS_PORT takes the same users.
# A failing config never takes down a sing-box that already works, unless a user that must be cut off could not be
# blocked. Needs SB_PORT and/or SBTLS_PORT (from apply.env).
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
SPARES=${SB_SPARES:-16}
touch devices.txt sb_spares.txt
# one run at a time (vpn_add_device takes a spare under the same lock)
exec 9>sb.lock
if command -v flock >/dev/null 2>&1; then flock -w 60 9 || true; fi
# the bytes counted so far go to usage.txt before the counters are rebuilt
[ -f sb_collect.sh ] && sh sb_collect.sh >/dev/null 2>&1 || true
# sb_rules.sh: counters and blocks. Run here after every change, and by the service before every start
# ("start"), because iptables rules are gone after a reboot.
cat > sb_rules.sh.new <<'EOR'
#!/bin/sh
# sb_rules.sh [start]   exit 1 = a user that must be blocked could not be
cd /etc/vpsforge-vpn || exit 1
BASE=${SB_MARK_BASE:-7700000}
# "start": what is on disk now is what sing-box is about to load
if [ "${1:-}" = start ]; then
  cp -f sb.users sb.loaded 2>/dev/null
  cp -f sb.sig sb.loaded.sig 2>/dev/null
fi
# blocked: every user sing-box has (loaded, or on disk) that is neither a device that is on nor a spare
files=""
for f in devices.txt sb_spares.txt sb.loaded sb.users; do [ -f "$f" ] && files="$files $f"; done
blocked=""
if [ -n "$files" ]; then
  blocked=$(awk -F'|' -v base="$BASE" '
    FILENAME == "devices.txt" { if ($2 != "" && ($8 == "" || $8 == "on")) ok[$2] = 1; next }
    FILENAME == "sb_spares.txt" { ok[$1] = 1; next }
    $2 != "" && !($2 in ok) && !seen[$1]++ { print base + $1 }
  ' $files)
fi
rc=0
for ipt in iptables ip6tables; do
  if ! command -v $ipt >/dev/null 2>&1; then
    # without the tool a blocked user is only cut off when this VPS has no way out over that protocol
    if [ -n "$blocked" ]; then
      [ "$ipt" = iptables ] && rc=1
      [ "$ipt" = ip6tables ] && [ -n "$(ip -6 route show default 2>/dev/null)" ] && rc=1
    fi
    continue
  fi
  $ipt -N VPSF_SBB 2>/dev/null
  $ipt -N VPSF_SBI 2>/dev/null
  $ipt -C OUTPUT -j VPSF_SBB 2>/dev/null || $ipt -I OUTPUT 1 -j VPSF_SBB 2>/dev/null
  $ipt -C INPUT -j VPSF_SBI 2>/dev/null || $ipt -I INPUT 1 -j VPSF_SBI 2>/dev/null
  # a start loads a clean config: the blocks of the old process go
  if [ "${1:-}" = start ]; then $ipt -F VPSF_SBB 2>/dev/null; $ipt -F VPSF_SBI 2>/dev/null; fi
  for m in $blocked; do
    # TCP gets a reset so open connections end at once; the rest is refused (or dropped)
    $ipt -C VPSF_SBB -p tcp -m mark --mark "$m" -j REJECT --reject-with tcp-reset 2>/dev/null \
      || $ipt -A VPSF_SBB -p tcp -m mark --mark "$m" -j REJECT --reject-with tcp-reset 2>/dev/null
    $ipt -C VPSF_SBB -m mark --mark "$m" -j REJECT 2>/dev/null || $ipt -C VPSF_SBB -m mark --mark "$m" -j DROP 2>/dev/null \
      || $ipt -A VPSF_SBB -m mark --mark "$m" -j REJECT 2>/dev/null || $ipt -A VPSF_SBB -m mark --mark "$m" -j DROP 2>/dev/null || rc=1
    # UDP replies of a connection opened before the block
    $ipt -C VPSF_SBI -p udp -m connmark --mark "$m" -j DROP 2>/dev/null \
      || $ipt -A VPSF_SBI -p udp -m connmark --mark "$m" -j DROP 2>/dev/null || rc=1
  done
  if [ -n "$blocked" ]; then
    $ipt -C OUTPUT -j VPSF_SBB 2>/dev/null || rc=1
    $ipt -C INPUT -j VPSF_SBI 2>/dev/null || rc=1
  fi
  $ipt -t mangle -N VPSF_SB 2>/dev/null || $ipt -t mangle -F VPSF_SB 2>/dev/null || continue
  $ipt -t mangle -C OUTPUT -j VPSF_SB 2>/dev/null || $ipt -t mangle -I OUTPUT 1 -j VPSF_SB 2>/dev/null || true
  $ipt -t mangle -C PREROUTING -j VPSF_SB 2>/dev/null || {
    $ipt -t mangle -I PREROUTING 1 -j VPSF_SB 2>/dev/null || true
    $ipt -t mangle -I PREROUTING 1 -m connmark ! --mark 0 -j CONNMARK --restore-mark 2>/dev/null || true
  }
  [ -f sb_marks.txt ] || continue
  held=0
  case "$($ipt -S VPSF_SBB 2>/dev/null; $ipt -S VPSF_SBI 2>/dev/null)" in *"-A "*) held=1 ;; esac
  while IFS='|' read -r m name; do
    # a device that was switched on again (renewed) while sing-box still had it: its block goes
    if [ "$held" = 1 ]; then
      $ipt -D VPSF_SBB -p tcp -m mark --mark "$m" -j REJECT --reject-with tcp-reset 2>/dev/null
      $ipt -D VPSF_SBB -m mark --mark "$m" -j REJECT 2>/dev/null
      $ipt -D VPSF_SBB -m mark --mark "$m" -j DROP 2>/dev/null
      $ipt -D VPSF_SBI -p udp -m connmark --mark "$m" -j DROP 2>/dev/null
    fi
    $ipt -t mangle -A VPSF_SB -m mark --mark "$m" -j CONNMARK --save-mark 2>/dev/null || true
  done < sb_marks.txt
done
exit $rc
EOR
mv -f sb_rules.sh.new sb_rules.sh
# devices that are on, "name|uuid"; a spare that became a device is no longer a spare
awk -F'|' '$2 != "" && ($8 == "" || $8 == "on") { print $1 "|" $2 }' devices.txt > sb_on.new
n=$(awk 'END { print NR }' sb_on.new)
awk -F'|' 'FILENAME == "devices.txt" { used[$2] = 1; next } $1 != "" && !($1 in used)' devices.txt sb_spares.txt > sb_spares.new
mv -f sb_spares.new sb_spares.txt
[ -f blocked_ips.txt ] || : > blocked_ips.txt
blk=""
while read -r bip; do
  [ -n "$bip" ] || continue
  blk="$blk, \"$bip\""
done < blocked_ips.txt
priv=""; sid=""
if [ -n "${SB_PORT:-}" ]; then
  priv=$(cat server.key)
  sid=$(cat short.id)
fi
if [ -n "${SBTLS_PORT:-}" ]; then
  [ -s tls.crt ] && [ -s tls.key ] || { echo "WARNING: tls.crt/tls.key are missing; sing-box TLS+Vision is left out." >&2; SBTLS_PORT=""; }
fi
[ -n "${SB_PORT:-}" ] || [ -n "${SBTLS_PORT:-}" ] || exit 0
PLAIN_PORT=""
if [ "$(cat tls_by 2>/dev/null)" = sb ] && [ -s tls.crt ] && [ -s tls.key ]; then PLAIN_PORT=${TLS_PORT:-}; fi
# the service file (rewritten when it differs: older ones did not tell sb_rules.sh that sing-box starts)
init=nohup
unit=""
unit_file=""
if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
  init=systemd
  unit_file=/etc/systemd/system/vpsforge-singbox.service
  unit=$(printf '%s\n' "[Unit]" "Description=VPSForge VPN (sing-box Reality and TLS+Vision for routers)" \
    "After=network-online.target" "[Service]" "ExecStartPre=-/bin/sh $D/sb_rules.sh start" \
    "ExecStart=/usr/local/bin/sing-box run -c $D/sb.json" "Restart=on-failure" "LimitNOFILE=1048576" \
    "[Install]" "WantedBy=multi-user.target")
elif command -v rc-service >/dev/null 2>&1; then
  init=openrc
  unit_file=/etc/init.d/vpsforge-singbox
  unit=$(printf '%s\n' "#!/sbin/openrc-run" "command=/usr/local/bin/sing-box" "command_args=\"run -c $D/sb.json\"" \
    "supervisor=supervise-daemon" "start_pre() { sh $D/sb_rules.sh start; }")
fi
# everything a running sing-box was started with, except the users
sig=$(
  {
    printf '%s\n' "${SB_PORT:-}" "${SBTLS_PORT:-}" "$PLAIN_PORT" "${SNI:-}" "$priv" "$sid" "$blk" "$unit"
    for f in "$D/sb_apply.sh" /usr/local/bin/sing-box tls.crt tls.key; do
      if [ -r "$f" ]; then sha256sum "$f" | awk '{ print $1 }'; else echo missing; fi
    done
  } | sha256sum | awk '{ print $1 }'
)
up=0
for c in /proc/[0-9]*/comm; do
  read -r x < "$c" 2>/dev/null && [ "$x" = "sing-box" ] && up=1 && break
done
restart=0
[ "$up" = 1 ] || restart=1
[ -f sb.loaded ] && [ "$(cat sb.loaded.sig 2>/dev/null)" = "$sig" ] || restart=1
if [ "$restart" = 0 ]; then
  while IFS='|' read -r name id; do
    grep -q "|$id\$" sb.loaded || { restart=1; break; }
  done < sb_on.new
fi
# the spare pool is refilled only when nobody is cut off by it (sing-box starts anyway, or nobody is on)
if [ "$restart" = 1 ] || [ "$n" -eq 0 ]; then
  have=$(awk 'END { print NR }' sb_spares.txt)
  while [ "$have" -lt "$SPARES" ]; do
    s=$(/usr/local/bin/sing-box generate uuid) && [ -n "$s" ] || break
    echo "$s" >> sb_spares.txt
    have=$((have + 1))
  done
fi
# a slot for every user: kept while sing-box may have it, never given to another one (sb_next)
{ cut -d'|' -f2 sb_on.new; cat sb_spares.txt; } > sb_want.new
top=$(cat sb_next 2>/dev/null)
old=""
for f in sb.loaded sb.users; do [ -f "$f" ] && old="$old $f"; done
awk -F'|' -v top="${top:-0}" '
  FILENAME != "sb_want.new" { if ($2 != "") { slot[$2] = $1; if ($1 + 0 > top) top = $1 + 0 } next }
  $1 != "" && !seen[$1]++ { if (!($1 in slot)) slot[$1] = ++top; print slot[$1] "|" $1 }
  END { print top + 0 > "sb_next" }
' $old sb_want.new > sb.users.new
awk -F'|' -v base="$BASE" 'FILENAME == "sb.users.new" { slot[$2] = $1; next } { print base + slot[$2] "|" $1 }' sb.users.new sb_on.new > sb_marks.txt
rm -f sb_want.new sb_on.new
# cut off who must be cut off, before anything below can fail
block_rc=0
sh sb_rules.sh || block_rc=1
[ "$block_rc" = 0 ] || restart=1
users=""
plain_users=""
outs=""
rules=""
while IFS='|' read -r slot id; do
  [ -n "$id" ] || continue
  m=$((BASE + slot))
  u="{\"name\":\"u$slot\",\"uuid\":\"$id\",\"flow\":\"xtls-rprx-vision\"}"
  p="{\"name\":\"u$slot\",\"uuid\":\"$id\"}"
  if [ -z "$plain_users" ]; then plain_users="$p"; else plain_users="$plain_users,$p"; fi
  o="{\"type\":\"direct\",\"tag\":\"out-$slot\",\"routing_mark\":$m}"
  r="{\"auth_user\":[\"u$slot\"],\"outbound\":\"out-$slot\"}"
  if [ -z "$users" ]; then users="$u"; outs="$o"; rules="$r"; else users="$users,$u"; outs="$outs,$o"; rules="$rules,$r"; fi
done < sb.users.new
ins=""
if [ -n "${SB_PORT:-}" ]; then
  ins="{\"type\": \"vless\", \"tag\": \"sb-in\", \"listen\": \"0.0.0.0\", \"listen_port\": $SB_PORT,
     \"users\": [$users],
     \"tls\": {\"enabled\": true, \"server_name\": \"$SNI\",
       \"reality\": {\"enabled\": true, \"handshake\": {\"server\": \"$SNI\", \"server_port\": 443},
         \"private_key\": \"$priv\", \"short_id\": [\"$sid\"]}}}"
fi
if [ -n "${SBTLS_PORT:-}" ]; then
  t="{\"type\": \"vless\", \"tag\": \"sb-tls\", \"listen\": \"0.0.0.0\", \"listen_port\": $SBTLS_PORT,
     \"users\": [$users],
     \"tls\": {\"enabled\": true, \"alpn\": [\"http/1.1\"],
       \"certificate_path\": \"$D/tls.crt\", \"key_path\": \"$D/tls.key\"}}"
  if [ -z "$ins" ]; then ins="$t"; else ins="$ins,
    $t"; fi
fi
if [ -n "$PLAIN_PORT" ]; then
  ins="$ins,
    {\"type\": \"vless\", \"tag\": \"sb-plain\", \"listen\": \"0.0.0.0\", \"listen_port\": $PLAIN_PORT,
     \"users\": [$plain_users],
     \"tls\": {\"enabled\": true, \"alpn\": [\"http/1.1\"],
       \"certificate_path\": \"$D/tls.crt\", \"key_path\": \"$D/tls.key\"}}"
fi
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
failed=0
if out=$(/usr/local/bin/sing-box check -c sb.json.new 2>&1); then
  mv -f sb.users.new sb.users
  echo "$sig" > sb.sig
  mv -f sb.json.new sb.json
  if [ -n "$unit_file" ] && [ "$(cat "$unit_file" 2>/dev/null)" != "$unit" ]; then
    printf '%s\n' "$unit" > "$unit_file"
    if [ "$init" = systemd ]; then
      chmod 644 "$unit_file" 2>/dev/null || true
      systemctl daemon-reload
      systemctl enable vpsforge-singbox >/dev/null 2>&1
    else
      chmod 755 "$unit_file"
      rc-update add vpsforge-singbox default >/dev/null 2>&1 || true
    fi
  fi
  if [ "$n" -gt 0 ] && [ "$restart" = 1 ]; then
    case "$init" in
      systemd)
        systemctl reset-failed vpsforge-singbox >/dev/null 2>&1 || true   # see apply.sh
        systemctl restart vpsforge-singbox || failed=1 ;;
      openrc) rc-service vpsforge-singbox restart 9>&- >/dev/null 2>&1 || rc-service vpsforge-singbox start 9>&- >/dev/null 2>&1 || failed=1 ;;
      nohup)
        pkill -x sing-box 2>/dev/null && sleep 1
        sh sb_rules.sh start || failed=1
        nohup /usr/local/bin/sing-box run -c "$D/sb.json" >/dev/null 2>&1 9>&- &
        ;;
    esac
  fi
else
  echo "$out" | tail -3
  rm -f sb.json.new sb.users.new
  failed=1
fi
# No device on: sing-box is stopped (sb.json then holds only spares, so a reboot lets nobody in). Also stopped when
# a user that must be cut off could not be blocked and no clean config could be started: better none than that one.
if [ "$n" -eq 0 ] || { [ "$failed" = 1 ] && [ "$block_rc" != 0 ]; }; then
  case "$init" in
    systemd) systemctl stop vpsforge-singbox >/dev/null 2>&1 || true ;;
    openrc) rc-service vpsforge-singbox stop >/dev/null 2>&1 || true ;;
    nohup) pkill -x sing-box 2>/dev/null || true ;;
  esac
fi
exit "$failed"
EOF_SB
}
