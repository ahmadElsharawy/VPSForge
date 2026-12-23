#!/bin/bash
# VPN test on a REAL host (Reality, Hysteria2, VLESS+TLS, sing-box Reality and TLS+Vision):   sudo bash scripts/vpn-test.sh
# Makes two test VPSs (vpnt-s = VPN server, vpnt-c = a "device" running Xray and Hysteria2 clients),
# connects with all three protocols, checks none reaches a private address, limits, the QR page and removal.
# The two test VPSs are kept for the next run (faster); CLEAN=1 removes them at the end.
set -uo pipefail
LIB_DIR="${LIB_DIR:-/opt/vpsforge/lib}"
S=vpnt-s; C=vpnt-c; X=vpnt-x; PORT="${VPN_TEST_PORT:-51990}"   # VPN_TEST_PORT=... on a server whose real VPN uses 51990
PASS=0; FAILN=0
export TERM=dumb
source "$LIB_DIR/load_vpsforge_lib.sh"; load_vpsforge_lib "$LIB_DIR"
get_network_info || exit 1; get_public_ip; load_settings
LOG=/tmp/vpsforge-vpn-test.log; : > "$LOG"
for f in "$(dirname "$0")/lib/vpn-test"/*.sh; do . "$f"; done
vpn_remove "$S" >/dev/null 2>&1 || true   # leftovers of an earlier run (the VPSs themselves are reused)

echo "-- create two test VPSs"
for v in "$S" "$C" "$X"; do
  if incus info "$v" >/dev/null 2>&1; then
    incus start "$v" >/dev/null 2>&1 || true; echo "PASS  reuse $v"
  else
    n=$(next_num); ok "create $v" create_vps "$v" "$n" 512 "$(vps_fixed_port "$n")" limited unlimited "" unlimited "" unlimited "" "$VPS_IMAGE" unlimited 0 0 n
  fi
done
SIP=$(get_ip "$S"); CIP=$(get_ip "$C"); XIP=$(get_ip "$X")
HOSTIF=$(ip -4 route get 1.1.1.1 | sed -n "s/.* src \([0-9.]*\).*/\1/p" | head -1)
# VPSForge keeps VPSs apart (isolation); a real device comes from outside the server.
# For this test only, let the "device" VPS reach the VPN VPS (removed again at the end).
[ -n "$SIP" ] && [ -n "$CIP" ] && [ -n "$XIP" ] && iso_open

echo "-- create the VPN"
TSNI="${VPN_TEST_SNI:-$VPN_SNI}"   # VPN_TEST_SNI=www.microsoft.com tests a chosen disguise site
ok "the disguise site speaks TLS 1.3 + HTTP/2" vpn_sni_supported "$TSNI"
ok "vpn_create" vpn_create "$S" "$PORT" "$TSNI"
ok "SNI saved on the VPS" test "$(vpn_get_sni "$S")" = "$TSNI"
ok "Xray runs inside the VPS" incus exec "$S" -- pgrep -x xray
ok "VPN port saved on the VPS" test "$(vpn_get_port "$S")" = "$PORT"
ok "the VPN VPS resolves through its own DNS cache" incus exec "$S" -- sh -c 'grep -q "^nameserver 127.0.0.1" /etc/resolv.conf && systemctl is-active --quiet dnsmasq && getent hosts www.google.com >/dev/null'
ok "TCP $PORT forwarded to the VPS" t_fwd
SBP=$(vpn_get_sb_port "$S")
ok "sing-box port saved (VPN port - 10000 when it is 1024 or more)" test "$SBP" = "$((PORT - 10000))" -o "$PORT" -lt 11024
ok "sing-box TCP $SBP forwarded to its inner port" grep -q "^tcp|0.0.0.0|$SBP|$SIP|$VPN_SB_INNER_PORT" "$PORT_FORWARD_RULES_FILE"
ok "forward listed in menu 11 file" grep -q "^tcp|0.0.0.0|$PORT|$SIP|$PORT" "$PORT_FORWARD_RULES_FILE"
ok "vpn_all_vps lists it" t_listed
no "a second VPN on the same VPS is refused" vpn_create "$S" 51980
ok "the first VPN is still there" incus exec "$S" -- pgrep -x xray

echo "-- devices"
ok "add device phone (unlimited)" vpn_add_device "$S" phone 0 0
SBPID=$(incus exec "$S" -- pgrep -x sing-box </dev/null)
ok "add device laptop (50 GB, 30 days)" vpn_add_device "$S" laptop 50 30
ok "adding a device did not restart sing-box" test "$(incus exec "$S" -- pgrep -x sing-box </dev/null)" = "$SBPID"
ok "Hysteria2 runs without AES preference (ChaCha20 for routers)" incus exec "$S" -- sh -c 'tr "\0" "\n" < /proc/$(pgrep -x hysteria | head -1)/environ | grep -q "^GODEBUG=cpu.aes=off"'
ok "an older VPN gets the new settings from the update" t_upgrade
# sing-box refuses an empty user list, so it only runs once a device exists
ok "sing-box runs inside the VPS" incus exec "$S" -- pgrep -x sing-box
ok "sing-box service starts at boot" incus exec "$S" -- systemctl is-enabled vpsforge-singbox
ok "sing-box listens on its inner port" incus exec "$S" -- sh -c "ss -tln | grep -q ':$VPN_SB_INNER_PORT '"
no "same name refused" vpn_add_device "$S" laptop 0 0
no "bad name refused" vpn_add_device "$S" "bad name" 0 0
ok "2 devices listed" test "$(vpn_list_devices "$S" | wc -l)" = "2"
LINK=$(vpn_device_link "$S" phone)
ok "device has a -TLS-VISION-ROUTER link to the sing-box TLS+Vision port" test "$(vpn_device_sub "$S" phone | grep -c "^vless://.*:$(vpn_get_sbtls_port "$S")?.*flow=xtls-rprx-vision&security=tls.*#.*-TLS-VISION-ROUTER$")" = "1"
ok "device has a -REALITY-ROUTER link to the sing-box port with fp=chrome" test "$(vpn_device_sub "$S" phone | grep -c "^vless://.*:$SBP?.*flow=xtls-rprx-vision.*fp=chrome.*#.*-REALITY-ROUTER$")" = "1"
ok "sing-box config has the devices' UUIDs, the Xray Reality key, short id and SNI" t_sb_conf
ok "the link carries the chosen SNI" grep -q "sni=$TSNI&" <<< "$LINK"
ok "phone link: vless, Reality, name IP-VPS-unl-unl" t_link
ok "laptop link name IP-VPS-30d-50GB" t_label
ok "QR code is printed" t_qr

echo "-- connect a device (Xray client inside the server, straight to the VPS address)"
ARCH=64; [ "$(uname -m)" = "aarch64" ] && ARCH=arm64-v8a
in_c 'test -x /usr/local/bin/xray' && echo "PASS  Xray client already on the device" || ok "install Xray client on the device" in_c "export DEBIAN_FRONTEND=noninteractive; apt-get -o Acquire::ForceIPv4=true update -qq && apt-get -o Acquire::ForceIPv4=true install -y -qq --no-install-recommends curl unzip ca-certificates >/dev/null && t=\$(mktemp -d) && curl -4 -fsSL -o \$t/x.zip https://github.com/XTLS/Xray-core/releases/download/$VPN_XRAY_VERSION/Xray-linux-$ARCH.zip && unzip -o -q \$t/x.zip xray -d /usr/local/bin"
# client config from a device's link -> socks proxy on 127.0.0.1:1080 inside the device
client_up phone
ok "phone goes online through the VPN" online
in_c 'curl -4 -s -m 40 --socks5-hostname 127.0.0.1:1080 -o /dev/null https://proof.ovh.net/files/100Mb.dat' >/dev/null 2>&1
ok "its traffic is counted (MB used, last active)" t_used

echo "-- all three protocols, and none reaches a private address (other VPSs, this server, cloud metadata)"
client_up_hy phone
ok "phone goes online through Hysteria2" online_via 1081
client_up_tls phone
ok "phone goes online through VLESS+TLS" online_via 1082
private_targets_up
ok "Reality cannot reach this server, other VPSs, the VPN VPS itself or its local services" private_blocked 1080
ok "Hysteria2 cannot reach this server, other VPSs, the VPN VPS itself or its local services" private_blocked 1081
ok "VLESS+TLS cannot reach this server, other VPSs, the VPN VPS itself or its local services" private_blocked 1082
private_targets_down
in_c 'pkill -x hysteria; pkill -f "[x]ray run -c /root/t.json"' >/dev/null 2>&1

echo "-- sing-box Reality (router link): online, counted in usage, private addresses blocked"
client_up_sb phone
ok "phone goes online through sing-box Reality" online_via 1083
ok "sing-box traffic is counted in the device usage" t_sb_used
private_targets_up
ok "sing-box cannot reach this server, other VPSs, the VPN VPS itself or its local services" private_blocked 1083
private_targets_down
in_c 'pkill -f "[x]ray run -c /root/tsb.json"' >/dev/null 2>&1

echo "-- sing-box TLS+Vision (router link): online, private addresses blocked"
TBP=$(vpn_get_sbtls_port "$S")
ok "sing-box TLS+Vision TCP $TBP forwarded to its inner port" grep -q "^tcp|0.0.0.0|$TBP|$SIP|$VPN_SBTLS_INNER_PORT" "$PORT_FORWARD_RULES_FILE"
ok "sing-box listens on its TLS+Vision inner port" incus exec "$S" -- sh -c "ss -tln | grep -q ':$VPN_SBTLS_INNER_PORT '"
client_up_sbtls phone
ok "phone goes online through sing-box TLS+Vision" online_via 1084
private_targets_up
ok "sing-box TLS+Vision cannot reach this server, other VPSs, the VPN VPS itself or its local services" private_blocked 1084
private_targets_down
in_c 'pkill -f "[x]ray run -c /root/tsbt.json"' >/dev/null 2>&1

echo "-- WireGuard and AmneziaWG: internet works, this server / other VPSs / the VPN VPS are closed"
ok "firewall inside the VPN VPS closes wg0 and awg0 to private ranges, this server and the VPS itself" t_fw_rules
ok "WireGuard tunnel comes up on the device" client_up_tun wg phone
ok "phone goes online through WireGuard" online_tun wgt
private_targets_up
ok "WireGuard cannot reach this server, other VPSs or private addresses" private_blocked wgt
private_targets_down
ok "AmneziaWG tunnel comes up on the device" client_up_tun awg phone
ok "phone goes online through AmneziaWG" online_tun awgt
private_targets_up
ok "AmneziaWG cannot reach this server, other VPSs or private addresses" private_blocked awgt
private_targets_down
tun_down

echo "-- data limit and days"
ok "give phone a 1 GB limit" vpn_set_device_limits "$S" phone 1 0
incus exec "$S" -- sh -c "awk -F'|' -v OFS='|' '\$1 == \"phone\" { \$2 = 2000000000 } { print }' $VPN_GUEST_DIR/usage.txt > /tmp/u && mv /tmp/u $VPN_GUEST_DIR/usage.txt" </dev/null
vpn_check_limits
ok "phone is switched off after its 1 GB" t_state phone off-data
no "phone can no longer go online" online
client_up_hy phone; no "phone can no longer go online through Hysteria2" online_via 1081
client_up_tls phone; no "phone can no longer go online through VLESS+TLS" online_via 1082
client_up_sb phone; no "phone can no longer go online through sing-box" online_via 1083
in_c 'pkill -x hysteria; pkill -f "[x]ray run -c /root/t.json"; pkill -f "[x]ray run -c /root/tsb.json"' >/dev/null 2>&1
ok "renew phone (unlimited)" vpn_set_device_limits "$S" phone 0 0
ok "phone is on again" t_state phone on
client_up phone
ok "phone goes online again" online
ok "give laptop 1 day" vpn_set_device_limits "$S" laptop 0 1
incus exec "$S" -- sh -c "awk -F'|' -v OFS='|' '\$1 == \"laptop\" { \$7 = 1000 } { print }' $VPN_GUEST_DIR/devices.txt > /tmp/d && mv /tmp/d $VPN_GUEST_DIR/devices.txt" </dev/null
vpn_check_limits
ok "laptop is switched off when its days are over" t_state laptop off-time
client_up laptop
no "laptop can no longer go online" online
ok "renew laptop for 30 days" vpn_set_device_limits "$S" laptop 0 30
client_up laptop
ok "laptop goes online again" online
no "bad limit refused" vpn_set_device_limits "$S" phone abc 1

echo "-- permanent subscription link"
P2=$((PORT + 1))
SUB=$(vpn_sub_url "$S" phone)
ok "subscription address printed" test -n "$SUB"
ok "subscription server runs" t_sub_service
ok "firewall lets the subscription in" t_in
ok "subscription gives the 6 links and the usage header" t_sub "${SUB/$PUBLIC_IP/127.0.0.1}"
ok "an app adding ?flag=... still gets it" t_sub "${SUB/$PUBLIC_IP/127.0.0.1}?flag=1"
no "wrong token is refused" curl -fsS -m 5 "http://127.0.0.1:$P2/s/0123456789abcdef0123456789abcdef"
no "a path trick is refused" curl -fsS -m 5 "http://127.0.0.1:$P2/s/..%2ftokens"
ok "give phone 20 GB and 7 days" vpn_set_device_limits "$S" phone 20 7
ok "the subscription shows the new days and GB at once" t_sub_name "${SUB/$PUBLIC_IP/127.0.0.1}" "${PUBLIC_IP}-${S}-7d-20GB"
ok "renew phone (unlimited)" vpn_set_device_limits "$S" phone 0 0
systemctl restart "vpsforge-vpnsub-$PORT"; sleep 2
ok "the same link works after the server restarts" t_sub "${SUB/$PUBLIC_IP/127.0.0.1}"

echo "-- QR page"
url=$(vpn_share_link "$S" phone 1)
path="/${url#http://*/}"
ok "page address printed" test -n "$url"
ok "page shows the QR code" t_page
ok "page shows the link to copy" t_page_link
ok "page shows the permanent subscription link" eval 'curl -fsS -m 5 "http://127.0.0.1:$P2$path" | grep -qF "/s/${SUB##*/s/}"'
ok "page subscription (old form .../sub) works while it lives" t_sub "http://127.0.0.1:$P2${path}sub"
no "wrong secret is refused" curl -fsS -m 5 "http://127.0.0.1:$P2/wrong/"
no "bad minutes refused" vpn_share_link "$S" phone 10m
exec 7<>"/dev/tcp/127.0.0.1/$P2"   # a browser-like connection that never sends anything
echo "      waiting 65 s for the page to expire (with a connection left open)..."; sleep 65
exec 7>&- 7<&-
no "page is gone after its time" curl -fsS -m 5 "http://127.0.0.1:$P2$path"
no "its folder is deleted" t_copy_left
ok "the subscription link still works after the page is gone" t_sub "${SUB/$PUBLIC_IP/127.0.0.1}"

echo "-- remove"
LSUB=$(vpn_sub_url "$S" laptop)
vpn_sub_refresh "$S" >/dev/null 2>&1
ok "laptop has a working subscription" t_sub "${LSUB/$PUBLIC_IP/127.0.0.1}"
LID=$(incus exec "$S" -- awk -F'|' '$1 == "laptop" { print $2 }' "$VPN_GUEST_DIR/devices.txt" </dev/null)
SBPID=$(incus exec "$S" -- pgrep -x sing-box </dev/null)
ok "remove a device" vpn_remove_device "$S" laptop
ok "1 device left" test "$(vpn_list_devices "$S" | wc -l)" = "1"
no "removed device is gone from sing-box" incus exec "$S" -- grep -q "$LID" "$VPN_GUEST_DIR/sb.json"
ok "removing a device did not restart sing-box" test "$(incus exec "$S" -- pgrep -x sing-box </dev/null)" = "$SBPID"
ok "the running sing-box has the removed device blocked" incus exec "$S" -- sh -c 'iptables -S VPSF_SBB | grep -q "REJECT"'
no "removed device is gone from Xray" incus exec "$S" -- grep -q '"email":"laptop"' "$VPN_GUEST_DIR/config.json"
no "removed device's subscription link stops" curl -fsS -m 5 "${LSUB/$PUBLIC_IP/127.0.0.1}"
ok "the other device's link still works" t_sub "${SUB/$PUBLIC_IP/127.0.0.1}"
ok "remove the VPN" vpn_remove "$S"
no "Xray stopped" incus exec "$S" -- pgrep -x xray
no "Xray program removed" incus exec "$S" -- test -e /usr/local/bin/xray
no "sing-box stopped" incus exec "$S" -- pgrep -x sing-box
no "sing-box program, service and counters removed" incus exec "$S" -- sh -c 'test -e /usr/local/bin/sing-box -o -e /etc/systemd/system/vpsforge-singbox.service || iptables -t mangle -S VPSF_SB'
no "sing-box TCP forward is gone" grep -q "|$SBP|" "$PORT_FORWARD_RULES_FILE"
no "sing-box port record is gone" test -n "$(vpn_get_sb_port "$S")"
no "sing-box TLS+Vision forward is gone" grep -q "|$TBP|$SIP|$VPN_SBTLS_INNER_PORT" "$PORT_FORWARD_RULES_FILE"
no "sing-box TLS+Vision port record is gone" test -n "$(vpn_get_sbtls_port "$S")"
no "VPN record is gone" test -n "$(vpn_get_port "$S")"
no "TCP forward is gone" t_fwd
no "forward file is clean" grep -q "|$PORT|" "$PORT_FORWARD_RULES_FILE"
no "subscription server stopped" t_sub_service
no "its service file is gone" test -e "/etc/systemd/system/vpsforge-vpnsub-$PORT.service"
no "its firewall opening is closed" t_in
no "its folder is gone" test -e "$VPN_SUB_DIR/$PORT"
no "the subscription link stops" curl -fsS -m 5 "${SUB/$PUBLIC_IP/127.0.0.1}"

echo "-- interrupted create leaves nothing"
( vpn_create "$S" "$PORT" >/dev/null 2>&1 & p=$!; sleep 2; kill -TERM $p; wait $p ) 2>/dev/null
sleep 2
no "no VPN record after an interrupted create" test -n "$(vpn_get_port "$S")"
no "no forward after an interrupted create" t_fwd

echo "-- cleanup"
private_targets_down
[ -n "$SIP" ] && [ -n "$CIP" ] && iso_close
vpn_remove "$S" >/dev/null 2>&1 || true
[ "${CLEAN:-0}" = "1" ] && cleanup
echo "RESULT: $PASS passed, $FAILN failed   (log: $LOG)"
