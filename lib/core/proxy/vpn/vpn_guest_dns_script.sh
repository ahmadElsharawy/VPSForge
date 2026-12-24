#!/bin/bash
# Print the script that gives a VPN VPS a caching resolver: dnsmasq on 127.0.0.1 asks four servers at once and takes the
# fastest answer; repeats come from the cache (an expired one at once, refreshed in the background). Without it every new
# connection through the VPN waited for 8.8.8.8 (86 ms from Jeddah, measured 2026-12-22; the cache answers in under 1 ms).
# resolv.conf points to it only after it answered; 8.8.8.8 stays as the fallback.
vpn_guest_dns_script() {
  cat <<'EOF_DNS'
#!/bin/sh
set -e
CONF=/etc/dnsmasq.d/vpsforge-vpn.conf
GW=$(ip -4 route show default | awk '{ print $3; exit }')
mkdir -p /etc/dnsmasq.d
# written before the package is installed: its first start must not take every address (systemd-resolved holds 127.0.0.53)
new=$(printf '%s\n' "listen-address=127.0.0.1" "bind-interfaces" "no-resolv" ${GW:+"server=$GW"} "server=8.8.8.8" \
  "server=1.1.1.1" "server=9.9.9.9" "all-servers" "cache-size=10000" "use-stale-cache=86400")
changed=0
old=$(cat "$CONF" 2>/dev/null || true)
[ "$old" = "$new" ] || { printf '%s\n' "$new" > "$CONF"; changed=1; }
if ! command -v dnsmasq >/dev/null 2>&1; then
  if command -v apt-get >/dev/null 2>&1; then
    DEBIAN_FRONTEND=noninteractive apt-get install -y -qq dnsmasq >/dev/null 2>&1 \
      || { apt-get update -qq >/dev/null 2>&1; DEBIAN_FRONTEND=noninteractive apt-get install -y -qq dnsmasq >/dev/null; }
  elif command -v apk >/dev/null 2>&1; then apk add -q dnsmasq
  elif command -v dnf >/dev/null 2>&1; then dnf install -y -q dnsmasq
  else echo "no package manager to install dnsmasq" >&2; exit 1
  fi
  changed=1
fi
# distributions that do not read /etc/dnsmasq.d on their own
[ -f /etc/default/dnsmasq ] || grep -q '^conf-dir=/etc/dnsmasq.d' /etc/dnsmasq.conf 2>/dev/null \
  || echo 'conf-dir=/etc/dnsmasq.d/,*.conf' >> /etc/dnsmasq.conf
if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
  systemctl enable dnsmasq >/dev/null 2>&1 || true
  if [ "$changed" = 1 ] || ! systemctl is-active --quiet dnsmasq; then systemctl restart dnsmasq || true; fi
else
  rc-update add dnsmasq default >/dev/null 2>&1 || true
  if [ "$changed" = 1 ] || ! rc-service dnsmasq status >/dev/null 2>&1; then rc-service dnsmasq restart >/dev/null 2>&1 || true; fi
fi
if ! python3 - <<'PY'
import socket, sys
q = b"\x12\x34\x01\x00\x00\x01\x00\x00\x00\x00\x00\x00\x03www\x06google\x03com\x00\x00\x01\x00\x01"
s = socket.socket(socket.AF_INET, socket.SOCK_DGRAM); s.settimeout(3)
for _ in range(3):
    try:
        s.sendto(q, ("127.0.0.1", 53)); r = s.recv(512)
        sys.exit(0 if r[:2] == b"\x12\x34" and r[3] & 15 == 0 else 1)
    except Exception:
        pass
sys.exit(1)
PY
then
  echo "the DNS cache does not answer; resolv.conf is left as it was" >&2
  if [ -n "$old" ] && [ "$old" != "$new" ]; then   # it worked with the settings from before: back to them
    printf '%s\n' "$old" > "$CONF"
    systemctl restart dnsmasq 2>/dev/null || rc-service dnsmasq restart >/dev/null 2>&1 || true
  fi
  exit 1
fi
want=$(printf 'nameserver 127.0.0.1\nnameserver 8.8.8.8\noptions timeout:1\n')
[ "$(cat /etc/resolv.conf 2>/dev/null)" = "$want" ] || { rm -f /etc/resolv.conf; printf '%s\n' "$want" > /etc/resolv.conf; chmod 644 /etc/resolv.conf; }
if [ -f /etc/resolv.conf.head ]; then printf 'nameserver 127.0.0.1\nnameserver 8.8.8.8\n' > /etc/resolv.conf.head; fi
EOF_DNS
}
