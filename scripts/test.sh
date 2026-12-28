#!/bin/bash
# Offline unit tests for the pure-logic parts of VPSForge (no incus/root needed).
#   scripts/test.sh
set -uo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"

pass=0; failn=0
for f in "$(dirname "$0")/lib/test"/*.sh; do . "$f"; done

# On Windows "python3" can be a Microsoft Store shortcut that only fails: use "python" in its place.
if ! python3 -c 1 >/dev/null 2>&1 && python -c 1 >/dev/null 2>&1; then
  python3() { python "$@"; }
fi

LIB_DIR="$ROOT/lib"
source "$LIB_DIR/load_vpsforge_lib.sh"
load_vpsforge_lib "$LIB_DIR"

# ram_mb
t "ram MiB"  512  "$(ram_mb 512MiB)"
t "ram GiB"  2048 "$(ram_mb 2GiB)"
t "ram unlimited" 0 "$(ram_mb Unlimited)"

# ZFS ARC cap: RAM/8, never below 64MiB
t "arc 8GiB host" 1073741824 "$(zfs_arc_max_bytes 8388608)"
t "arc 1GiB host floor" 134217728 "$(zfs_arc_max_bytes 1048576)"
t "arc 256MiB host min 64MiB" 67108864 "$(zfs_arc_max_bytes 262144)"
zfs_arc_max_bytes abc >/dev/null && r=ok || r=bad; t "arc bad input refused" bad "$r"

# CPU allowance and split
is_valid_cpu_allowance 70 && r=ok || r=bad;  t "allowance 70 ok" ok "$r"
is_valid_cpu_allowance 1 && r=ok || r=bad;   t "allowance 1 ok" ok "$r"
is_valid_cpu_allowance 100 && r=ok || r=bad; t "allowance 100 ok" ok "$r"
is_valid_cpu_allowance 0 && r=ok || r=bad;   t "allowance 0 refused" bad "$r"
is_valid_cpu_allowance 101 && r=ok || r=bad; t "allowance 101 refused" bad "$r"
is_valid_cpu_allowance -5 && r=ok || r=bad;  t "allowance negative refused" bad "$r"
is_valid_cpu_allowance 3.5 && r=ok || r=bad; t "allowance float refused" bad "$r"
is_valid_cpu_allowance abc && r=ok || r=bad; t "allowance letters refused" bad "$r"
is_valid_cpu_allowance " 5" && r=ok || r=bad; t "allowance space refused" bad "$r"

split_cpu_value "2@70"; t "split 2@70 cores" "2" "$CPU_CORES_PART"; t "split 2@70 allowance" "70" "$CPU_ALLOWANCE_PART"
split_cpu_value "@70";  t "split @70 cores" "" "$CPU_CORES_PART";   t "split @70 allowance" "70" "$CPU_ALLOWANCE_PART"
split_cpu_value "2";    t "split 2 cores" "2" "$CPU_CORES_PART";    t "split 2 allowance" "" "$CPU_ALLOWANCE_PART"
split_cpu_value "";     t "split empty cores" "" "$CPU_CORES_PART"; t "split empty allowance" "" "$CPU_ALLOWANCE_PART"

# forward rules read from backups must be safe
is_valid_port_forward_rule tcp "" 8080 80 && r=ok || r=bad; t "rule ok" ok "$r"
is_valid_port_forward_rule tcp any 8080 80 && r=ok || r=bad; t "rule any ext_ip ok" ok "$r"
is_valid_port_forward_rule tcp "" 22 22 && r=ok || r=bad; t "rule host ssh port refused" bad "$r"
is_valid_port_forward_rule tcp "1.2.3.4 -j ACCEPT" 8080 80 && r=ok || r=bad; t "rule ip injection refused" bad "$r"
is_valid_port_forward_rule icmp "" 8080 80 && r=ok || r=bad; t "rule bad proto refused" bad "$r"
is_valid_port_forward_rule udp 0.0.0.0 70000 80 && r=ok || r=bad; t "rule port range" bad "$r"

# usernames
is_valid_username "alice"     && r=ok || r=bad; t "user alice" ok "$r"
is_valid_username "a'; rm -rf" && r=ok || r=bad; t "user injection" bad "$r"
is_valid_username "1abc"      && r=ok || r=bad; t "user digit-first" bad "$r"
is_valid_username ""          && r=ok || r=bad; t "user empty" bad "$r"

# fixed ports
t "port num 1" 9001 "$(vps_fixed_port 1)"
t "port num 12" 9012 "$(vps_fixed_port 12)"
p=$(vps_fixed_port custom); [[ "$p" =~ ^9[0-9]{3}$ ]] && r=ok || r=bad; t "port hash range" ok "$r"

# number selection parser
parse_number_selection "1,3" 5;   t "parse 1,3" "1 3" "${SELECTED_NUMS[*]}"
parse_number_selection "2-4" 5;   t "parse 2-4" "2 3 4" "${SELECTED_NUMS[*]}"
parse_number_selection "a" 3;     t "parse all" "1 2 3" "${SELECTED_NUMS[*]}"
parse_number_selection "9" 3 && r=ok || r=bad; t "parse out of range" bad "$r"
parse_number_selection "0" 3 && r=ok || r=bad; t "parse zero" bad "$r"

# image candidates
t "normalize minimal" "images:ubuntu/24.04" "$(normalize_image_alias images:ubuntu/24.04/minimal)"
first=$(resolve_image_candidates "24.04" | head -1); t "candidates first" "24.04" "$first"

debian_c=$(resolve_image_candidates images:debian/12 | tr '
' ' ')
case "$debian_c" in *ubuntu*) r=bad;; *) r=ok;; esac; t "debian choice never falls back to ubuntu" ok "$r"
ubuntu_c=$(resolve_image_candidates images:ubuntu/jammy | tr '
' ' ')
case "$ubuntu_c" in *"images:ubuntu/noble"*) r=ok;; *) r=bad;; esac; t "ubuntu choice keeps its fallbacks" ok "$r"

# check_fixed_port_available must work with POSIX awk (mawk/busybox/gawk)
iptables() { cat <<'EOF'
DNAT       tcp  --  0.0.0.0/0            0.0.0.0/0            tcp dpt:9001 to:10.0.0.101:22
EOF
}
check_fixed_port_available vps2 10.0.0.102 9001 >/dev/null && r=ok || r=bad; t "port conflict detected" bad "$r"
check_fixed_port_available vps1 10.0.0.101 9001 >/dev/null && r=ok || r=bad; t "port same owner ok" ok "$r"
check_fixed_port_available vps3 10.0.0.103 9003 >/dev/null && r=ok || r=bad; t "port free ok" ok "$r"
unset -f iptables

# dashboard helper
out=$(echo '[{"name":"vps1","status":"Running","config":{"limits.cpu":"2","user.vpsforge.ip":"10.0.0.101"},"expanded_config":{"limits.memory":"512MiB"},"state":{"memory":{"usage":104857600},"network":{"eth0":{"counters":{"bytes_received":2048,"bytes_sent":1048576}}}},"devices":{}}]' \
  | python3 "$ROOT/lib/dashboard/dashboard_helper.py" / 1000 off 10 1.2.3.4 vX --only-table 2>&1)
case "$out" in *vps1*100MB*512MB*) r=ok;; *) r=bad; echo "$out";; esac
t "dashboard row renders" ok "$r"

# --- reverse-proxy helpers (temporary Caddy folder, no caddy binary needed) ---
CADDY_CONF_DIR=$(mktemp -d); MAIN_CADDYFILE="$CADDY_CONF_DIR/Caddyfile"
printf 'a.example.com {
    reverse_proxy http://10.0.0.5:80
    reverse_proxy /api/* https://10.0.0.5:8443 {
        transport http {
            tls_insecure_skip_verify
        }
    }
}
' > "$CADDY_CONF_DIR/vps1.caddy"
update_vps_proxy_ip vps1 10.0.0.9
t "proxy ip: root route updated" 1 "$(grep -c 'http://10.0.0.9:80' "$CADDY_CONF_DIR/vps1.caddy")"
t "proxy ip: path route updated, https kept" 1 "$(grep -c 'reverse_proxy /api/\* https://10.0.0.9:8443' "$CADDY_CONF_DIR/vps1.caddy")"
t "proxy ip: old ip gone" 0 "$(grep -c '10.0.0.5' "$CADDY_CONF_DIR/vps1.caddy")"
t "domain owner found" vps1 "$(domain_used_by_other_vps a.example.com vps2)"
domain_used_by_other_vps a.example.com vps1 >/dev/null && r=bad || r=ok; t "domain not 'other' for its owner" ok "$r"
domain_used_by_other_vps nothere.example.com vps2 >/dev/null && r=bad || r=ok; t "unused domain is free" ok "$r"
printf '# my caddy
{
    email me@x.com
}
example.org {
}
' > "$MAIN_CADDYFILE"
cloudflare_has_foreign_global_block "$MAIN_CADDYFILE" && r=yes || r=no; t "detect user's global block" yes "$r"
printf '# BEGIN VPSFORGE CLOUDFLARE
{
    servers {
    }
}
# END VPSFORGE CLOUDFLARE
example.org {
}
' > "$MAIN_CADDYFILE"
cloudflare_has_foreign_global_block "$MAIN_CADDYFILE" && r=yes || r=no; t "own block is not foreign" no "$r"
cloudflare_remove_block "$MAIN_CADDYFILE"
t "own block removed, rest kept" "example.org {" "$(grep -v '^$' "$MAIN_CADDYFILE" | head -1)"
routes=$(list_proxy_routes)
t "list_proxy_routes finds both routes" 2 "$(echo "$routes" | grep -c .)"
t "list_proxy_routes root route" "vps1|a.example.com|/|http://10.0.0.9:80|2" "$(echo "$routes" | sed -n 1p)"
t "list_proxy_routes path route" "vps1|a.example.com|/api/*|https://10.0.0.9:8443|3" "$(echo "$routes" | sed -n 2p)"
rm -rf "$CADDY_CONF_DIR"

# list_proxy_routes handles multi-domain headers and nested blocks
CADDY_CONF_DIR=$(mktemp -d)
cat << 'EOF' > "$CADDY_CONF_DIR/vps1.caddy"
example.com {
    handle /api/* {
        reverse_proxy 10.0.0.2:8080
    }
}
site1.com, site2.com {
    reverse_proxy 10.0.0.3:80
}
EOF
routes=$(list_proxy_routes)
t "list_proxy_routes multi-domain and nested count" 3 "$(echo "$routes" | grep -c .)"
t "list_proxy_routes nested block keeps domain" "vps1|example.com|/|10.0.0.2:8080|3" "$(echo "$routes" | sed -n 1p)"
t "list_proxy_routes multi-domain first" "vps1|site1.com|/|10.0.0.3:80|7" "$(echo "$routes" | sed -n 2p)"
t "list_proxy_routes multi-domain second" "vps1|site2.com|/|10.0.0.3:80|7" "$(echo "$routes" | sed -n 3p)"

# _caddy_insert_proxy_line inserts into multi-domain block without creating duplicate block
tmpconf="$CADDY_CONF_DIR/vps1.caddy"
_caddy_insert_proxy_line "$tmpconf" "site2.com" "    reverse_proxy /api/* 10.0.0.3:8080"
t "caddy insert: no duplicate site block" 0 "$(grep -c '^site2.com {' "$tmpconf")"
t "caddy insert: directive added" 1 "$(grep -c 'reverse_proxy /api/\* 10.0.0.3:8080' "$tmpconf")"
t "caddy insert: new route listed for site1" 1 "$(list_proxy_routes | grep -c 'vps1|site1.com|/api/\*|10.0.0.3:8080')"
t "caddy insert: new route listed for site2" 1 "$(list_proxy_routes | grep -c 'vps1|site2.com|/api/\*|10.0.0.3:8080')"
rm -rf "$CADDY_CONF_DIR"

# --- remembered defaults (last answer becomes the default) ---
PREFS_FILE=$(mktemp)
t "pref fallback when nothing saved" 7 "$(pref_get ram_value 7)"
pref_set ram_value 512
t "pref returns the saved value" 512 "$(pref_get ram_value 7)"
pref_set ram_value 256
t "a new answer replaces the old one" 256 "$(pref_get ram_value 7)"
t "only one line per key" 1 "$(grep -c '^ram_value=' "$PREFS_FILE")"
pref_set bad-key x && r=bad || r=ok; t "bad key refused" ok "$r"
# the shared resource question: Enter repeats the last limit
pref_set ram_mode 1; pref_set ram_value ""
RAM_MODE_RESULT=""; RAM_VALUE_RESULT=""
printf '2
512
' | ask_mode_and_value vpsX ram RAM RAM MB "in MB" is_valid_ram_value >/dev/null
t "limit chosen -> mode saved" 2 "$(pref_get ram_mode 1)"
t "limit chosen -> value saved" 512 "$(pref_get ram_value 0)"
RAM_MODE_RESULT=""; RAM_VALUE_RESULT=""
ask_mode_and_value vpsX ram RAM RAM MB "in MB" is_valid_ram_value <<< $'

' >/dev/null
t "Enter Enter repeats: mode" limited "$RAM_MODE_RESULT"
t "Enter Enter repeats: value" 512 "$RAM_VALUE_RESULT"
ask_mode_and_value vpsX ram RAM RAM MB "in MB" is_valid_ram_value <<< "1" >/dev/null
RAM_MODE_RESULT=""; ask_mode_and_value vpsX ram RAM RAM MB "in MB" is_valid_ram_value <<< "" >/dev/null
t "after choosing unlimited it becomes the default" unlimited "$RAM_MODE_RESULT"
ask_mode_and_value vpsX ram RAM RAM MB "in MB" is_valid_ram_value <<< $'2
5
0
0' >/dev/null && r=bad || r=ok
t "typing 0 backs out" ok "$r"

# ask_cpu_allowance and ask_cpu_mode
CPU_ALLOWANCE_RESULT=""; ask_cpu_allowance vpsX <<< "" >/dev/null
t "cpu allowance Enter defaults to 70" 70 "$CPU_ALLOWANCE_RESULT"
CPU_ALLOWANCE_RESULT=""; ask_cpu_allowance vpsX <<< "85" >/dev/null
t "cpu allowance custom value" 85 "$CPU_ALLOWANCE_RESULT"
CPU_ALLOWANCE_RESULT=""; ask_cpu_allowance vpsX <<< "" >/dev/null
t "cpu allowance remembered default" 85 "$CPU_ALLOWANCE_RESULT"
ask_cpu_allowance vpsX <<< "0" >/dev/null && r=bad || r=ok
t "cpu allowance 0 backs out" ok "$r"

CPU_MODE_RESULT=""; CPU_VALUE_RESULT=""
ask_cpu_mode vpsX <<< $'1
75
' >/dev/null
t "ask_cpu_mode unlimited with allowance mode" unlimited "$CPU_MODE_RESULT"
t "ask_cpu_mode unlimited with allowance value" "@75" "$CPU_VALUE_RESULT"

rm -f "$PREFS_FILE"

# --- wizard: 0 goes back ONE step ---
WZ_LOG=""
run_wizard wz_a wz_b wz_c
t "back from step 2 returns to step 1 only (a b a b c)" "ababc" "$WZ_LOG"
run_wizard wz_first_back wz_a && r=done || r=left; t "back on the first step leaves the wizard" left "$r"
run_wizard wz_a wz_abort wz_c; t "an error stops the wizard with its code" 1 "$?"

# --- run_guarded: failure runs the cleanup and reports the reason ---
GUARD_CLEANED=""
out=$(run_guarded "guard_cleanup" guard_ok); t "guard: success runs no cleanup" "" "$GUARD_CLEANED"
run_guarded "guard_cleanup" guard_fail >/dev/null; t "guard: failure runs cleanup with the reason" "cleaned:disk is full" "$GUARD_CLEANED"
t "guard: reason is kept" "disk is full" "$GUARD_REASON"

# --- conflicts: duplicate website route / the server's own SSH port ---
CADDY_CONF_DIR=$(mktemp -d)
printf 'a.example.com {
    reverse_proxy http://10.0.0.5:80
    reverse_proxy /api/* http://10.0.0.5:3000
}
' > "$CADDY_CONF_DIR/vps1.caddy"
proxy_route_exists a.example.com "" >/dev/null && r=conflict || r=free; t "same domain root route is a conflict" conflict "$r"
proxy_route_exists a.example.com "/api" >/dev/null && r=conflict || r=free; t "same folder is a conflict (/api = /api/*)" conflict "$r"
proxy_route_exists a.example.com "/other" >/dev/null && r=conflict || r=free; t "another folder is free" free "$r"
proxy_route_exists b.example.com "" >/dev/null && r=conflict || r=free; t "another domain is free" free "$r"
msg=$(proxy_route_exists a.example.com "/api"); case "$msg" in *CONFLICT*already*linked*) r=ok;; *) r=bad;; esac; t "the conflict message says what is wrong" ok "$r"
rm -rf "$CADDY_CONF_DIR"
port_forward_host_conflict 22 tcp >/dev/null && r=free || r=blocked; t "forwarding port 22 is refused" blocked "$r"
ss() { echo 'LISTEN 0 4096 0.0.0.0:8123 0.0.0.0:* users:(("myserver",pid=5,fd=3))'; }
t "host program on a port is named" myserver "$(host_port_owner 8123 tcp)"
port_forward_host_conflict 8123 tcp >/dev/null; t "a port used by the server asks for confirmation" 2 "$?"
unset -f ss

# --- recovery never touches an operation that is still running ---
if [ -r /proc/$$/stat ]; then
  me_start=$(sed 's/^.*) //' /proc/$$/stat | awk '{print $20}')
  vps_state_owner_alive "$$:$me_start" && r=alive || r=dead; t "owner alive: this running process" alive "$r"
  vps_state_owner_alive "999999:1" && r=alive || r=dead;     t "owner dead: unknown pid" dead "$r"
  vps_state_owner_alive "$$:1" && r=alive || r=dead;         t "owner dead: pid reused (other start time)" dead "$r"
  vps_state_owner_alive "" && r=alive || r=dead;             t "owner dead: empty" dead "$r"
fi

# --- Incus protection is present ---
t "incus: compatibility self-test exists" function "$(type -t incus_compat_check)"
t "incus: pin function exists" function "$(type -t incus_pin)"
t "incus: health check exists" function "$(type -t ensure_incus_alive)"
t "image names resolve" "images:ubuntu/noble" "$(resolve_image_candidates images:ubuntu/noble | head -1)"

# --- Caddy: taking over one domain keeps the other domains of that VPS ---
cf=$(mktemp)
printf 'a.com, b.com {
  reverse_proxy 1.2.3.4:80
}
' > "$cf"
caddy_unlink_domain "$cf" a.com
t "caddy unlink: other domain stays" "b.com {" "$(head -n 1 "$cf")"
caddy_unlink_domain "$cf" b.com
[ -f "$cf" ] && r=kept || r=deleted
t "caddy unlink: file removed when no domain is left" deleted "$r"
rm -f "$cf"

# several site blocks in one file
printf 'a.com {
  reverse_proxy 1.1.1.1:80
}
b.com, c.com {
  reverse_proxy 1.1.1.1:81
}
' > "$cf"
caddy_unlink_domain "$cf" c.com
t "caddy unlink: domain in a later block" "b.com {" "$(sed -n 4p "$cf")"
caddy_unlink_domain "$cf" a.com
t "caddy unlink: first block removed whole" "b.com {" "$(head -n 1 "$cf")"
t "caddy unlink: its body is gone" 0 "$(grep -c '1.1.1.1:80' "$cf")"
rm -f "$cf"

# one json call answers the name-by-ip lookup (fake incus, no server needed)
incus() { echo '[{"name":"v1","config":{"user.vpsforge.ip":"10.0.0.5","user.vpsforge.ssh_port":"9001"}},{"name":"v2","config":{},"state":{"network":{"eth0":{"addresses":[{"family":"inet","address":"10.0.0.6"}]}}}}]'; }
t "inventory: saved ip + port" "v1|10.0.0.5|9001" "$(vps_inventory | head -n 1)"
t "inventory: live ip fallback" "v2|10.0.0.6|" "$(vps_inventory | tail -n 1)"
t "name by ip" v2 "$(get_vps_name_by_ip 10.0.0.6)"
unset -f incus

# old kernels: keep the running one and the newest, list the rest
old=$(printf '%s
' linux-image-7.0.0-1013-oracle linux-modules-7.0.0-1011-oracle linux-modules-7.0.0-1012-oracle linux-modules-extra-6.17.0-1020-oracle linux-modules-7.0.0-1013-oracle bash incus | select_old_kernel_packages 7.0.0-1012-oracle | tr '
' ' ')
t "old kernels selected" "linux-modules-7.0.0-1011-oracle linux-modules-extra-6.17.0-1020-oracle " "$old"
old=$(printf '%s
' linux-oracle-6.17-headers-6.17.0-1011 linux-oracle-6.17-tools-6.17.0-1011 linux-oracle-7.0-headers-7.0.0-1013 linux-headers-7.0.0-1013-oracle linux-image-7.0.0-1013-oracle | select_old_kernel_packages 7.0.0-1013-oracle | tr '
' ' ')
t "old shared header/tool packages selected" "linux-oracle-6.17-headers-6.17.0-1011 linux-oracle-6.17-tools-6.17.0-1011 " "$old"
old=$(printf '%s\n' linux-headers-6.8.0-49 linux-headers-6.8.0-49-generic linux-image-6.8.0-49-generic linux-headers-6.8.0-50 linux-image-6.8.0-50-generic linux-image-6.8.0-51-generic | select_old_kernel_packages 6.8.0-50-generic | tr '\n' ' ')
t "generic kernel: its shared headers package goes too" "linux-headers-6.8.0-49 linux-headers-6.8.0-49-generic linux-image-6.8.0-49-generic " "$old"
t "no kernels: nothing" "" "$(printf 'bash
' | select_old_kernel_packages 7.0.0-1-oracle)"

# VPN link names: days and GB left
PUBLIC_IP=1.2.3.4
t "label unlimited" "1.2.3.4-v1-unl-unl" "$(_vpn_label_from v1 0 0 0)"
t "label fresh 50 GB" "1.2.3.4-v1-unl-50GB" "$(_vpn_label_from v1 0 50 0)"
t "label 47.5 GB left shows 47" "1.2.3.4-v1-unl-47GB" "$(_vpn_label_from v1 2684354560 50 0)"
t "label under 10 GB has a decimal" "1.2.3.4-v1-unl-2.5GB" "$(_vpn_label_from v1 8053063680 10 0)"
t "label used more than the limit" "1.2.3.4-v1-unl-0GB" "$(_vpn_label_from v1 99999999999 10 0)"
t "label days left" "1.2.3.4-v1-30d-unl" "$(_vpn_label_from v1 0 0 $(( $(date +%s) + 30 * 86400 - 60 )))"
t "label time is over" "1.2.3.4-v1-0d-unl" "$(_vpn_label_from v1 0 0 1000)"
links=$(VPN_TLS_PORT_OFFSET=10000 _vpn_links_from ID PUB SID L 51990 r.com t.com h.com 443 41990)
t "five links" "5" "$(wc -l <<< "$links" | tr -d ' ')"
t "four links without a sing-box port" "4" "$(VPN_TLS_PORT_OFFSET=10000 _vpn_links_from ID PUB SID L 51990 r.com t.com h.com 443 | wc -l | tr -d ' ')"
t "sing-box router link" "vless://ID@1.2.3.4:41990?encryption=none&flow=xtls-rprx-vision&security=reality&sni=r.com&fp=chrome&pbk=PUB&sid=SID&type=tcp#L-REALITY-ROUTER" "$(sed -n 5p <<< "$links")"
t "reality link" "vless://ID@1.2.3.4:51990?encryption=none&flow=xtls-rprx-vision&security=reality&sni=r.com&fp=chrome&pbk=PUB&sid=SID&type=tcp#L-REALITY" "$(sed -n 1p <<< "$links")"
t "hysteria2 link" "hysteria2://ID@1.2.3.4:443/?insecure=1&sni=h.com#L-HY2" "$(sed -n 2p <<< "$links")"
t "tls link port and sni" "yes" "$(sed -n 3p <<< "$links" | grep -q '^vless://ID@1.2.3.4:61990?security=tls.*sni=t.com#L-TLS$' && echo yes)"
pin=$(printf 'a%.0s' $(seq 64))
t "hysteria2 link carries the certificate pin" "hysteria2://ID@1.2.3.4:443/?insecure=1&sni=h.com&pinSHA256=$pin#L-HY2" "$(VPN_TLS_PORT_OFFSET=10000 _vpn_links_from ID PUB SID L 51990 r.com t.com h.com 443 "" "" "$pin" | sed -n 2p)"
t "a broken pin is left out" "hysteria2://ID@1.2.3.4:443/?insecure=1&sni=h.com#L-HY2" "$(VPN_TLS_PORT_OFFSET=10000 _vpn_links_from ID PUB SID L 51990 r.com t.com h.com 443 "" "" "sha256 error" | sed -n 2p)"
links=$(VPN_TLS_PORT_OFFSET=10000 _vpn_links_from ID PUB SID L 51990 r.com t.com h.com 443 41990 31990)
t "six links with a sing-box TLS+Vision port" "6" "$(wc -l <<< "$links" | tr -d ' ')"
t "sing-box TLS+Vision router link" "vless://ID@1.2.3.4:31990?encryption=none&flow=xtls-rprx-vision&security=tls&alpn=http/1.1&allowInsecure=1&insecure=1&type=tcp&sni=t.com#L-TLS-VISION-ROUTER" "$(sed -n 6p <<< "$links")"
t "TLS+Vision link without the Reality router port" "L-TLS-VISION-ROUTER" "$(VPN_TLS_PORT_OFFSET=10000 _vpn_links_from ID PUB SID L 51990 r.com t.com h.com 443 "" 31990 | sed -n 5p | sed 's/.*#//')"
t "router tls link has no fingerprint" "yes" "$(sed -n 4p <<< "$links" | grep -q '#L-TLS-ROUTER$' && ! sed -n 4p <<< "$links" | grep -q 'fp=' && echo yes)"
unset PUBLIC_IP links

# VPN SNI names
t "sni ok" ok "$(is_valid_vpn_sni www.microsoft.com && echo ok || echo bad)"
t "sni with scheme refused" bad "$(is_valid_vpn_sni https://www.microsoft.com && echo ok || echo bad)"
t "sni with space refused" bad "$(is_valid_vpn_sni 'a b.com' && echo ok || echo bad)"
t "sni single word refused" bad "$(is_valid_vpn_sni localhost && echo ok || echo bad)"

# VPN AmneziaWG port picker (_vpn_pick_awg_port)
awg_rules_bak="${PORT_FORWARD_RULES_FILE:-}"
PORT_FORWARD_RULES_FILE=$(mktemp)
host_port_owner() { echo ""; }
iptables() { echo ""; }
t "awg port picker: picks first free port (443)" "443" "$(_vpn_pick_awg_port 9999)"
host_port_owner() { [ "$1" = "443" ] && [ "$2" = "udp" ] && echo "xray" || true; }
printf 'udp|0.0.0.0|2053|10.0.0.5|51821\n' > "$PORT_FORWARD_RULES_FILE"
iptables() { echo "-A PREROUTING -p udp -m udp --dport 4443 -j DNAT --to-destination 10.0.0.6:51821"; }
t "awg port picker: skips host, rules-file, and live iptables ports" "8443" "$(_vpn_pick_awg_port 9999)"
host_port_owner() { echo "busy"; }
t "awg port picker: returns fallback when all ports busy" "9999" "$(_vpn_pick_awg_port 9999)"
unset -f host_port_owner iptables
rm -f "$PORT_FORWARD_RULES_FILE"
PORT_FORWARD_RULES_FILE="$awg_rules_bak"
unset awg_rules_bak

# tunnel records (fake incus keeps the metadata in a file)
tunnel_store=$(mktemp)
incus() {
  case "$1 $2" in
    "config get") cat "$tunnel_store";;
    "config set") printf '%s' "$5" > "$tunnel_store";;
    "config unset") : > "$tunnel_store";;
  esac
}
tunnel_record_set v1 8080 3000 8080 "" active
tunnel_record_set v1 9090 4000 "" test.example.com stopped
t "tunnel records: two saved" 2 "$(tunnel_get_records v1 | wc -l)"
t "tunnel records: first one" "8080|3000|8080||active" "$(tunnel_get_records v1 | head -n 1)"
tunnel_record_set v1 8080 3001 8080 "" stopped
t "tunnel records: same port replaces" "8080|3001|8080||stopped" "$(tunnel_get_records v1 | tail -n 1)"
t "tunnel records: still two" 2 "$(tunnel_get_records v1 | wc -l)"
tunnel_record_delete v1 8080
t "tunnel records: delete one" "9090|4000||test.example.com|stopped" "$(tunnel_get_records v1)"
tunnel_record_delete v1 9090
t "tunnel records: none left" 0 "$(tunnel_get_records v1 | wc -l)"
unset -f incus
rm -f "$tunnel_store"

# Windows tunnel block: names are unique per server, nothing is left unreplaced, here-string closer at column 0
t "windows id: server + ports" "1_2_3_4_9001_5789" "$(tunnel_windows_id 1.2.3.4 9001 5789)"
fake_key=$(mktemp); printf -- '-----BEGIN FAKE KEY-----\nABC123\n-----END FAKE KEY-----\n' > "$fake_key"
win_block=$(tunnel_access_script vftun5789 1.2.3.4 9001 5789 3000 "$fake_key")
lin_block=$(tunnel_access_linux_script vftun5789 1.2.3.4 9001 5789 3000 "$fake_key")
rm -f "$fake_key"
t "tunnel login name: one per tunnel port" "vftun5789" "$(tunnel_access_user 5789)"
t "windows script: no placeholder left" 0 "$(grep -c '@[A-Z]*@' <<< "$win_block")"
t "windows script: key here-string closed at column 0" 1 "$(grep -c "^'@$" <<< "$win_block")"
t "windows script: toggle here-string closed at column 0" 1 "$(grep -c "^'@ | Set-Content" <<< "$win_block")"
t "windows script: the key is inside" 1 "$(grep -c 'ABC123' <<< "$win_block")"
t "windows script: whole script is one block" "& {" "$(head -n 1 <<< "$win_block")"
t "windows script: no password and no root login" 0 "$(grep -ci 'root@' <<< "$win_block")"
t "windows script: only that tunnel port is forwarded" 1 "$(grep -c -F -- '-R "0.0.0.0:5789:${h}:3000" -p 9001 vftun5789@1.2.3.4' <<< "$win_block" | awk '{ print ($1 >= 1) ? 1 : 0 }')"
t "windows script: checks 127.0.0.1 and ::1 before connecting (not just localhost)" 1 "$(grep -c -F -- '"127.0.0.1", "::1"' <<< "$win_block" | awk '{ print ($1 >= 1) ? 1 : 0 }')"

# Linux / macOS / OpenWrt tunnel setup script and remove command
t "linux script: valid POSIX sh" "ok" "$(printf '%s\n' "$lin_block" | sh -n 2>/dev/null && echo ok || echo bad)"
t "linux script: no placeholder left" 0 "$(grep -c '@[A-Z]*@' <<< "$lin_block")"
t "linux script: the key is inside" 1 "$(grep -c 'ABC123' <<< "$lin_block")"
t "linux script: private key chmod 600" 1 "$(grep -c -F 'chmod 600 "$KEY"' <<< "$lin_block")"
t "linux script: no root login" 0 "$(grep -ci 'root@' <<< "$lin_block")"
t "linux script: uses vftun target" 1 "$(grep -c -F "TARGET='vftun5789@1.2.3.4'" <<< "$lin_block")"
t "linux script: supports dropbearconvert and dbclient" 1 "$(grep -q -F 'dropbearconvert openssh dropbear' <<< "$lin_block" && grep -q -F -- '-y -N -K 30 -i "$DBKEY"' <<< "$lin_block" && echo 1 || echo 0)"
t "linux script: supports procd, systemd, launchd, and while-loop fallback" 1 "$(grep -q 'USE_PROCD=1' <<< "$lin_block" && grep -q 'Restart=always' <<< "$lin_block" && grep -q 'KeepAlive' <<< "$lin_block" && grep -q 'sleep 5' <<< "$lin_block" && echo 1 || echo 0)"
lin_rm=$(print_linux_tunnel_remove vftun5789 1.2.3.4 9001 5789 3000)
t "linux remove: valid POSIX sh" "ok" "$(printf '%s\n' "$lin_rm" | sh -n 2>/dev/null && echo ok || echo bad)"
t "linux remove: matches tunnel id and vftun target, no root" 1 "$(grep -q '1_2_3_4_9001_5789' <<< "$lin_rm" && grep -q 'vftun5789@1.2.3.4' <<< "$lin_rm" && ! grep -qi 'root@' <<< "$lin_rm" && echo 1 || echo 0)"
unset win_block lin_block lin_rm

# Show settings screen (stubbed prepare + incus)
tunnel_access_prepare() { TUNNEL_ACCESS_USER="vftun5789"; TUNNEL_ACCESS_PASS="abc"; return 0; }
incus() { printf -- '-----BEGIN FAKE KEY-----\nSECRET99\n-----END FAKE KEY-----\n'; }
set_out=$(tunnel_connect_show_settings v1 1.2.3.4 9001 5789 3000)
t "show settings: prints host, port, user, -R spec and key, no root" 1 "$(grep -q 'Host:.*1.2.3.4' <<< "$set_out" && grep -q 'SSH port:.*9001' <<< "$set_out" && grep -q 'User:.*vftun5789' <<< "$set_out" && grep -q '0.0.0.0:5789:localhost:3000' <<< "$set_out" && grep -q 'SECRET99' <<< "$set_out" && ! grep -qi 'root@' <<< "$set_out" && echo 1 || echo 0)"
unset -f tunnel_access_prepare incus
unset set_out

# every site block of a saved Caddy file is read, not only the first line
caddy_text=$(printf 'a.com, b.com {
  reverse_proxy http://1.2.3.4:80
}
c.com {
  handle /x {
    respond ok
  }
}
')
t "caddy_site_domains: all blocks" "a.com b.com c.com" "$(caddy_site_domains <<< "$caddy_text" | tr '
' ' ' | sed 's/ $//')"

# vps_ssh_forward_enabled: only the flag n turns the public SSH forward off (incus is stubbed)
incus() { echo "n"; }
vps_ssh_forward_enabled v1 && r=on || r=off; t "ssh_forward flag n: disabled" off "$r"
incus() { echo "y"; }
vps_ssh_forward_enabled v1 && r=on || r=off; t "ssh_forward flag y: enabled" on "$r"
incus() { echo ""; }
vps_ssh_forward_enabled v1 && r=on || r=off; t "ssh_forward flag empty: enabled" on "$r"
incus() { return 1; }
vps_ssh_forward_enabled v1 && r=on || r=off; t "ssh_forward incus fails: enabled" on "$r"
unset -f incus

# CPU mode and allowance setting, preserve, print, and details
declare -A fake_cfg=()
incus() {
  case "$1 $2" in
    "config get") echo "${fake_cfg["$3:$4"]:-}";;
    "config set") fake_cfg["$3:$4"]="$5";;
    "config unset") unset 'fake_cfg["'"$3:$4"'"]';;
  esac
}
get_host_cpu_count() { echo 4; }
set_cpu_mode_for_vps v1 limited "2@70"
t "set cpu cores" "2" "${fake_cfg["v1:limits.cpu"]:-}"
t "set cpu allowance" "140ms/100ms" "${fake_cfg["v1:limits.cpu.allowance"]:-}"
t "set cpu cap stored" "70" "${fake_cfg["v1:user.vpsforge.cpu_cap"]:-}"

set_cpu_mode_for_vps v1 unlimited "@100"
t "set cpu cores unlimited" "" "${fake_cfg["v1:limits.cpu"]:-}"
t "set cpu allowance 100 unset" "" "${fake_cfg["v1:limits.cpu.allowance"]:-}"

set_cpu_mode_for_vps v1 unlimited "@80"
get_vps_ram_limit_mb() { echo 512; }
get_vps_disk_limit_gb() { echo 10; }
get_vps_network_limit_mbit() { echo 100; }
get_vps_user() { echo "root"; }
get_vps_password() { echo "root"; }
preserve_vps_settings v1
t "preserved cpu limit format" "@80" "$PRESERVED_CPU_LIMIT"
t "preserved cpu mode stays unlimited" "unlimited" "$PRESERVED_CPU_MODE"
p_out=$(print_preserved_settings v1 9001)
case "$p_out" in *"CPU: unlimited, 80% cap"*) r=ok;; *) r=bad;; esac
t "print preserved cpu with cap" ok "$r"

details_cpu=$(_details_format_cpu_display v1)
case "$details_cpu" in *"4 / 4 / 4 Cores, 80% cap"*) r=ok;; *) r=bad;; esac
t "details format cpu shows cap" ok "$r"

unset -f incus get_host_cpu_count get_vps_ram_limit_mb get_vps_disk_limit_gb get_vps_network_limit_mbit get_vps_user get_vps_password
unset fake_cfg

# VPN sing-box port picker (_vpn_pick_sb_port): VPN port - 10000, else the fallback list
sb_rules_bak="${PORT_FORWARD_RULES_FILE:-}"
PORT_FORWARD_RULES_FILE=$(mktemp)
VPN_TLS_PORT_OFFSET=10000
host_port_owner() { echo ""; }
iptables() { echo ""; }
t "sb port picker: VPN port - 10000" "41990" "$(_vpn_pick_sb_port 51990)"
t "sb port picker: 46000 gives 36000" "36000" "$(_vpn_pick_sb_port 46000)"
t "sb port picker: low VPN port uses the fallback list" "8443" "$(_vpn_pick_sb_port 8000)"
printf 'tcp|0.0.0.0|41990|10.0.0.5|18445
' > "$PORT_FORWARD_RULES_FILE"
t "sb port picker: skips a port in the rules file" "8443" "$(_vpn_pick_sb_port 51990)"
host_port_owner() { [ "$1" = "8443" ] && echo "xray" || true; }
iptables() { echo "-A PREROUTING -p tcp -m tcp --dport 2096 -j DNAT --to-destination 10.0.0.6:18445"; }
t "sb port picker: skips host and live iptables ports" "2087" "$(_vpn_pick_sb_port 51990)"
host_port_owner() { echo "busy"; }
t "sb port picker: prints nothing when all ports are busy" "" "$(_vpn_pick_sb_port 51990)"
host_port_owner() { echo ""; }
iptables() { echo ""; }
: > "$PORT_FORWARD_RULES_FILE"
t "sbtls port picker: VPN port - 20000" "31990" "$(_vpn_pick_sbtls_port 51990)"
t "sbtls port picker: low VPN port uses the fallback list" "2053" "$(_vpn_pick_sbtls_port 8000)"
printf 'tcp|0.0.0.0|31990|10.0.0.5|18446\ntcp|0.0.0.0|2053|10.0.0.6|18446\n' > "$PORT_FORWARD_RULES_FILE"
t "sbtls port picker: skips ports in the rules file" "2083" "$(_vpn_pick_sbtls_port 51990)"
host_port_owner() { echo "busy"; }
t "sbtls port picker: prints nothing when all ports are busy" "" "$(_vpn_pick_sbtls_port 51990)"
unset -f host_port_owner iptables
rm -f "$PORT_FORWARD_RULES_FILE"
PORT_FORWARD_RULES_FILE="$sb_rules_bak"
unset sb_rules_bak

# VPN scripts that live inside the VPS: syntax and the sing-box parts
for gs in vpn_guest_sb_script vpn_guest_sb_collect_script vpn_guest_hy_collect_script vpn_guest_apply_script vpn_guest_check_script; do
  t "$gs is valid sh" "ok" "$("$gs" | sh -n 2>/dev/null && echo ok || echo bad)"
done
t "apply script runs sb_apply.sh before Hysteria2" "yes" "$(vpn_guest_apply_script | awk '/sh sb_apply.sh/ { a = NR } /^# Hysteria2: its own service/ { h = NR } END { print (a && h && a < h) ? "yes" : "no" }')"
t "hy.yaml uses BBR (ignoreClientBandwidth)" "yes" "$(vpn_guest_apply_script | grep -q 'ignoreClientBandwidth: true' && echo yes)"
t "check script collects sing-box bytes" "yes" "$(vpn_guest_check_script | grep -q 'sh sb_collect.sh' && echo yes)"
t "sing-box checksums cover amd64 and arm64" "2" "$(printf '%s
' "$VPN_SB_SHA256" | grep -cE '^(amd64|arm64)=[0-9a-f]{64}$')"

t "xray routes private ranges and this server's addresses to block" "yes" "$(vpn_guest_apply_script | grep -q '"outboundTag": "block", "ip": \["0.0.0.0/8", "10.0.0.0/8".*"127.0.0.0/8".*\$blk\]' && echo yes)"
t "hysteria2 acl rejects the blocked addresses" "yes" "$(vpn_guest_apply_script | grep -q 'reject(\$bip)' && echo yes)"
t "sing-box rejects private and blocked addresses" "yes" "$(vpn_guest_sb_script | grep -q 'ip_is_private' && vpn_guest_sb_script | grep -q '100.64.0.0/10.*\$blk' && echo yes)"
t "wireguard and amneziawg units are made world-readable (0644), not left at umask 0600" "2" "$(( $(vpn_guest_wg_script | grep -c 'chmod 644 /etc/systemd/system/vpsforge-wg.service') + $(vpn_guest_awg_script | grep -c 'chmod 644 /etc/systemd/system/vpsforge-awg.service') ))"
nt=$(net_tuning_case)
for kv in "net.ipv4.tcp_fastopen=3" "net.ipv4.tcp_mtu_probing=1" "net.ipv4.tcp_slow_start_after_idle=0" "net.ipv4.tcp_tw_reuse=1" "net.ipv4.tcp_fin_timeout=15" "net.ipv4.ip_local_port_range=1024 65535" "net.ipv4.tcp_max_syn_backlog=8192" "net.core.default_qdisc=fq"; do
  t "host net tuning writes $kv" 1 "$(printf '%s\n' "$nt" | sed '/^---orig/,$d' | grep -c -x -F "$kv")"
done
for kv in "net.core.somaxconn=4096" "net.core.netdev_max_backlog=50000"; do
  t "host net tuning keeps a value that is already big enough and writes it for reboots: $kv" 1 "$(printf '%s\n' "$nt" | sed '/^---orig/,$d' | grep -c -x -F "$kv")"
done
t "host net tuning does not save a value it did not change (somaxconn, netdev_max_backlog)" 0 "$(printf '%s\n' "$nt" | sed '1,/^---orig/d' | grep -c -E '^net.core.(somaxconn|netdev_max_backlog)=')"
ntb=$(NET_TUNING_BIG=1 net_tuning_case)
for kv in "net.core.rmem_max=33554432" "net.ipv4.tcp_wmem=4096 16384 16777216" "net.core.default_qdisc=fq"; do
  t "host net tuning on a host already tuned by hand writes $kv" 1 "$(printf '%s\n' "$ntb" | sed '/^---orig/,$d' | grep -c -x -F "$kv")"
done
t "host net tuning on a host already tuned by hand saves none of those" 0 "$(printf '%s\n' "$ntb" | sed '1,/^---orig/d' | grep -c -E '^net.(core.(rmem_max|default_qdisc)|ipv4.tcp_wmem)=')"
t "host net tuning skips a setting this kernel does not have" 0 "$(printf '%s\n' "$nt" | sed '/^---orig/,$d' | grep -c 'tcp_max_tw_buckets')"
t "host net tuning saves the old value for uninstall" 1 "$(printf '%s\n' "$nt" | sed '1,/^---orig/d' | grep -c -x -F 'net.ipv4.ip_local_port_range=32768 60999')"
zi=$(zram_case install); zn=$(zram_case nozram); zr=$(zram_case run); zg=$(zram_case guard)
zhas() { printf '%s\n' "$1" | grep -c -x -F "$2"; }
t "zram: the script is written and executable" 2 "$(( $(zhas "$zi" script=yes) + $(zhas "$zi" exec=yes) ))"
t "zram: the unit runs that script at boot" 2 "$(( $(zhas "$zi" unit_execstart=ok) + $(zhas "$zi" unit_wantedby=ok) ))"
t "zram: the unit is enabled and started" 1 "$(zhas "$zi" enabled=yes)"
t "zram: no zram in the kernel: nothing is written, nothing is enabled" 3 "$(( $(zhas "$zn" script=no) + $(zhas "$zn" unit=no) + $(zhas "$zn" enabled=no) ))"
t "zram: the script sizes the swap at half of the RAM (4000000 kB -> 2048000000)" 1 "$(zhas "$zr" disksize=2048000000)"
t "zram: the script uses zstd, mkswap, swapon priority 100 and page-cluster 0" 4 "$(( $(zhas "$zr" algo=zstd) + $(zhas "$zr" mkswap=yes) + $(zhas "$zr" swapon=yes) + $(zhas "$zr" pagecluster=yes) ))"
t "zram: a zram swap that is already on is left alone (disksize untouched, no swapon)" 3 "$(( $(zhas "$zg" disksize=) + $(zhas "$zg" swapon=no) + $(zhas "$zg" script_rc=0) ))"
t "self-heal: wg0 down is applied again" applied "$(heal_case down - 51820)"
t "self-heal: wg0 up is left alone" none "$(heal_case up - 51820)"
t "self-heal: not run for 'collect' (apply.sh calls that)" none "$(heal_case down collect 51820)"
t "self-heal: a VPN without WireGuard is left alone" none "$(heal_case down - -)"
t "awg_apply waits for the old amneziawg-go to let go of the port before 'up'" 1 "$(vpn_guest_awg_script | grep -c 'pgrep -x amneziawg-go')"
t "awg_apply and wg_apply retry 'up' and fail loudly when it never comes up" 2 "$(( $(vpn_guest_awg_script | grep -c 'could not come up') + $(vpn_guest_wg_script | grep -c 'could not come up') ))"
t "wireguard and amneziawg forward-reject the blocked addresses" "2" "$(( $(vpn_guest_wg_script | grep -c 'blocked_ips.txt') / 3 + $(vpn_guest_awg_script | grep -c 'blocked_ips.txt') / 3 ))"

dns=$(vpn_guest_dns_script)
t "DNS cache script parses with sh" "ok" "$(printf '%s\n' "$dns" | sh -n && echo ok)"
t "DNS cache asks all servers at once" "yes" "$(printf '%s\n' "$dns" | grep -q '"all-servers"' && echo yes)"
t "DNS cache has four upstreams (gateway + 8.8.8.8, 1.1.1.1, 9.9.9.9)" "4" "$(printf '%s\n' "$dns" | grep -oE '"server=[^"]+"' | wc -l | tr -d ' ')"
t "resolv.conf changes only after the cache answered" "yes" "$(printf '%s\n' "$dns" | awk '/^if ! python3/{p=NR} /> \/etc\/resolv.conf/{if (!w) w=NR} END {if (p && w > p) print "yes"}')"
t "Hysteria2 service tells Go the CPU has no AES (ChaCha20 for routers), systemd and openrc" "2" "$(vpn_guest_apply_script | grep -cE '"(export )?(Environment=)?GODEBUG=cpu.aes=off,cpu.pmull=off,cpu.pclmulqdq=off"')"
# Tailscale on a VPN's VPS: the guest script and what copies and removal do (a pretend incus)
vpn_ts_case() {
  local g r st=""
  g=$(vpn_ts_guest_script)
  t "tailscale: the guest script parses with sh" ok "$(printf '%s\n' "$g" | sh -n && echo ok)"
  t "tailscale: an exit node that leaves DNS and routes alone" 1 "$(printf '%s\n' "$g" | grep -c -- 'tailscale up --advertise-exit-node --accept-dns=false --accept-routes=false')"
  t "tailscale: IPv4 and IPv6 forwarding, kept after a restart" 1 "$(printf '%s\n' "$g" | grep -c 'ip_forward=1.*ipv6.conf.all.forwarding=1.*/etc/sysctl.d/99-vpsforge-ts.conf')"
  # os-release sets NAME and others in the guest: the machine's name must survive it (the script's own words are run)
  t "tailscale: the machine is named after its VPS, not after its system" "myvps" "$(
    incus() { case "$1" in exec) printf '%s\n' "$4" "NAME=Ubuntu; ID=ubuntu; PRETTY_NAME=Ubuntu" "$(grep -oE -- '--hostname=.*' | sed 's/^--hostname=/echo /')" | sh ;; esac; }
    vpn_ts_enable myvps 2>/dev/null)"
  t "tailscale: it does not update itself" 2 "$(printf '%s\n' "$g" | grep -cE 'auto-update=false|apt-mark hold tailscale')"
  r=$(mktemp)
  (
    incus() { case "$*" in "config get v user.vpsforge.vpn_ts") echo "$st" ;; *) echo "$*" >> "$r" ;; esac; }
    vpn_sub_devices_detach() { :; }; is_vps_running() { return 1; }; vpn_get_port() { :; }
    vpn_ts_remove v; echo first >> "$r"
    st=1; vpn_ts_remove v; echo second >> "$r"
    st=""; vpn_copy_forget v   # also when it was put there by hand
  ) >/dev/null 2>&1
  t "tailscale: the wizard asks, and shows the link only when wanted" "ask link " "$(
    clear() { :; }; vpn_create() { :; }; vpn_get_hy_port() { :; }; vpn_add_device_wizard() { :; }; vpn_ts_enable() { :; }
    vpn_ts_status() { echo "login|https://login.example/x"; }; read() { answer=n; }
    run_wizard() { case "$*" in *step_sni\ vpn_wizard_step_tailscale\ *confirm) printf 'ask ' ;; esac; VW_VPS=v VW_PORT=8443 VW_TS=$want; }
    want=y; vpn_create_wizard | grep -oE '^ask|login.example' | sed 's/login.example/link/' | tr '\n' ' '
    want=n; vpn_create_wizard | grep -c login.example | sed 's/^0$//' | tr -d '\n'
  )"
  t "tailscale: removal touches nothing where VPSForge did not put it" first "$(head -n 1 "$r")"
  t "tailscale: removal forgets it" 1 "$(sed '/^second$/,$d' "$r" | grep -c -x 'config unset v user.vpsforge.vpn_ts')"
  t "tailscale: a copy does not keep the original's identity" 1 "$(sed '1,/^second$/d' "$r" | grep -c 'file delete v/var/lib/tailscale/tailscaled.state')"
  rm -f "$r"
}

hy2_hot_case
xray_service_case
programs_case
sb_hot_case
sni_chacha20_case
tunnel_tuning_case
tls_by_case
support_tunnels_case
reboot_check_case
vpn_copy_case
vpn_ts_case
xray_cut_case
blocked_ips_case
guest_tuning_case
leading_zero_case
usage_race_case
sub_steady_case
tls_cert_case
# an update reaches VPNs made before it: every guest script is rewritten and the settings applied once per change
RG=$(mktemp -d); mkdir -p "$RG/a" "$RG/b"; echo old > "$RG/a/apply.sh"; echo old > "$RG/b/apply.sh"
(
  VPN_GUEST_DIR=/g
  vpn_all_vps() { printf 'a|x\nb|x\n'; }
  is_vps_running() { return 0; }
  vpn_sub_refresh() { return 0; }
  vpn_guest_dns() { return 0; }
  # a program was replaced in b, and does not run after the first apply: the settings are applied again with the old one
  _vpn_programs_fetch() { VPN_NEW=""; }
  _vpn_programs_swap() { VPN_PROGS=""; [ ! -f "$RG/prog" ] || [ "$1" != b ] || { VPN_PROGS=" xray:1"; rm -f "$RG/prog" "$RG/b/applied.sig"; }; }
  _vpn_programs_settle() { echo "$1 $3" >> "$RG/settled"; return 1; }
  _vpn_guest_run_script() { echo "$1" >> "$RG/applied"; [ ! -f "$RG/fail" ]; }
  incus() { local v="$2" kv=(); shift 2; while [ "$1" != "--" ]; do case "$1" in --env) kv+=("$2"); shift ;; esac; shift; done; shift
    [ "$1" = grep ] && return 0; env "${kv[@]}" D="$RG/$v" "$@"; }
  vpn_guest_scripts_refresh >/dev/null; n1=$(wc -l < "$RG/applied")
  vpn_guest_scripts_refresh >/dev/null; n2=$(wc -l < "$RG/applied")
  rm -f "$RG/b/applied.sig"; : > "$RG/fail"; vpn_guest_scripts_refresh >/dev/null 2>&1; rm -f "$RG/fail"
  vpn_guest_scripts_refresh >/dev/null; n3=$(wc -l < "$RG/applied")
  : > "$RG/prog"; vpn_guest_scripts_refresh >/dev/null; echo "$(($(wc -l < "$RG/applied") - n3)) $(cat "$RG/settled")" > "$RG/result2"
  # two launches at once: the second says it waits, and starts only when the first is done
  vpn_guest_dns() { [ "$1" = a ] || return 0; echo in >> "$RG/order"; sleep 1; echo out >> "$RG/order"; }
  PENDING_DIR=$RG; vpn_guest_scripts_refresh >/dev/null & sleep 0.3; vpn_guest_scripts_refresh > "$RG/second"; wait
  echo "$(tr '\n' ' ' < "$RG/order")$(grep -c 'waiting for it' "$RG/second")" > "$RG/result3"
  PENDING_DIR=$RG/none/none; rm -f "$RG/order"; vpn_guest_scripts_refresh >/dev/null 2>&1; wc -l < "$RG/order" | tr -d ' ' >> "$RG/result3"
  echo "$((n1)) $((n2)) $((n3)) $(vpn_guest_apply_script | cmp -s - "$RG/b/apply.sh" && echo new) $(ls "$RG/a"/*.sh | wc -l | tr -d ' ')" > "$RG/result"
)
t "update applies new VPN settings once to every VPN, and again only after a failure" "2 2 4 new 9" "$(cat "$RG/result")"
t "update: a new program that does not run: put back and the settings applied again" "2 b yes" "$(cat "$RG/result2")"
t "update: two launches at once go one after the other; a lock file that cannot be made stops nothing" "in out in out 1 2" "$(tr '\n' ' ' < "$RG/result3" | sed 's/ $//')"
rm -rf "$RG"
# support tunnels come back by themselves after a silent drop: 45 s server timeout, watchdog, and Dropbear clients that exit
watch=$(tunnel_watch_script)
t "tunnel watchdog parses with sh" "ok" "$(printf '%s\n' "$watch" | sh -n && echo ok)"
t "tunnel ssh rules drop a silent connection after 45 s" 1 "$(grep -c 'ClientAliveInterval 15\\nClientAliveCountMax 3' "$LIB_DIR/core/proxy/tunnel/enable_vps_tunnel_access.sh")"
WD=$(mktemp -d); mkdir -p "$WD/etc" "$WD/proc/net" "$WD/proc/55"; : > "$WD/etc/8080.serve"
printf 'Uid:\t4242\t4242\t4242\t4242\n' > "$WD/proc/55/status"
printf '%s\n' "$watch" | sed "s|/proc/|$WD/proc/|g; s|^D=.*|D=$WD/etc|" > "$WD/watch.sh"
# two looks of the watchdog over a fake /proc: prints what it cut
wd_run() { printf '%s\n' 'id() { echo 4242; }' 'kill() { echo "cut $1"; }' 'n=0; sleep() { n=$((n+1)); [ "$n" -lt 2 ] || exit 0; }' | cat - "$WD/watch.sh" | sh; }
: > "$WD/proc/net/tcp"
t "tunnel watchdog cuts a login that stays connected with its port closed" "cut 55" "$(wd_run)"
echo '   0: 00000000:1F90 00000000:0000 0A 00000000:00000000' > "$WD/proc/net/tcp"
t "tunnel watchdog leaves a working tunnel alone" "" "$(wd_run)"
unset -f wd_run; rm -rf "$WD"; unset watch
tk=$(mktemp); echo KEY > "$tk"; lin=$(tunnel_access_linux_script vftun5789 1.2.3.4 9001 5789 3000 "$tk"); rm -f "$tk"
t "linux script: dbclient exits when the port is refused (procd and loop)" 2 "$(grep -c -F -- '-i "$DBKEY" $DBOPT -R' <<< "$lin")"
t "linux script: the same under systemd" 1 "$(grep -c -F -- '-i \"$DBKEY\" $DBOPT -R' <<< "$lin")"
t "linux script: the same under launchd" 1 "$(grep -c -x -F '    $DBPLIST' <<< "$lin")"
unset lin
RT=$(mktemp)
(
  tunnel_all_records() { printf 'a|1|2|3||active\na|4|5|6||stopped\nb|1|2|3||active\n'; }
  is_vps_running() { [ "$1" = a ]; }
  enable_vps_tunnel_access() { echo "$1" >> "$RT"; }
  tunnel_guest_refresh
)
t "update refreshes tunnels once per running VPS" "a" "$(cat "$RT")"
rm -f "$RT"
# the metadata DROP is the first FORWARD rule, once, above every ACCEPT (the first matching rule wins)
t "metadata DROP: first on a fresh install" "1 1 1 1" "$(metadata_rule_case fresh)"
t "metadata DROP: still first, and only once, after more runs" "1 1 1 1" "$(metadata_rule_case again)"
t "metadata DROP: moved to the top on a server where it was too low" "1 1 1 1" "$(metadata_rule_case old)"
echo "Passed: $pass  Failed: $failn"
[ "$failn" -eq 0 ]
