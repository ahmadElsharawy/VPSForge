#!/bin/bash
# Check host Caddy service status, ensure ports 80 and 443 are open, and detect conflicts.
_diagnose_caddy_service() {
  echo -n "[1/4] Checking Host Caddy Service & Ingress Ports 80/443... "
  if systemctl is-active --quiet caddy; then
    open_web_ports
    echo "OK (Caddy is running & ports 80/443 open on host)"
    if proxy_port_conflicts; then
      return 1
    fi
    return 0
  else
    echo "FAILED"
    echo "  ⚠️  Caddy service is NOT running on this server!"
    echo "     Run 'systemctl start caddy' and check 'journalctl -u caddy -e'."
    return 1
  fi
}
