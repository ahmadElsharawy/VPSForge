#!/bin/bash
# Give a VPS fixed DNS servers (8.8.8.8 then 1.1.1.1, 1 s timeout: 1.1.1.1 is blocked from some clouds,
# Oracle Jeddah measured 2026-12-07, and every lookup waited 5-10 s). Some systems (for example Alpine with dhcpcd)
# rewrite /etc/resolv.conf themselves, so those are told to leave it alone first.
# A brand-new container can refuse file writes for a few seconds while its root filesystem is still being
# prepared (seen on the first start of a fresh image), so the write is retried before giving up.
configure_guest_dns() {
  local name="${1:-}" try=0
  [ -n "$name" ] || return 0
  until incus exec "$name" -- sh -c '
    set -e
    # dhcpcd would overwrite resolv.conf with the DHCP/RA answers: stop it from touching the file
    if [ -f /etc/dhcpcd.conf ] && ! grep -q "nohook resolv.conf" /etc/dhcpcd.conf; then
      echo "nohook resolv.conf" >> /etc/dhcpcd.conf
      if command -v rc-service >/dev/null 2>&1; then rc-service dhcpcd restart >/dev/null 2>&1 || true; fi
      sleep 1
    fi
    # dhcpcd copies resolv.conf.head to the top of whatever it writes: our DNS survives even if it rewrites the file
    if command -v dhcpcd >/dev/null 2>&1 || [ -f /etc/dhcpcd.conf ]; then
      printf "nameserver 8.8.8.8
nameserver 1.1.1.1
" > /etc/resolv.conf.head
    fi
    rm -f /etc/resolv.conf
    cat > /etc/resolv.conf <<EOF
nameserver 8.8.8.8
nameserver 1.1.1.1
options edns0 trust-ad timeout:1
EOF
    chmod 644 /etc/resolv.conf
  ' 2>/dev/null; do
    try=$((try + 1))
    if [ "$try" -ge 8 ]; then
      echo "ERROR: Failed to configure DNS inside $name."
      return 1
    fi
    sleep 4
  done
}
