#!/bin/bash
# Configure IP forwarding, inter-VPS isolation, and Caddy firewall ports.
_ensure_setup_network() {
  sysctl -w net.ipv4.ip_forward=1 >/dev/null
  echo 'net.ipv4.ip_forward=1' > /etc/sysctl.d/99-incus-forwarding.conf

  setup_inter_vps_isolation

  # Ensure host firewall permits incoming HTTP (80) and HTTPS (443) for Caddy Reverse Proxy
  open_web_ports
}
