#!/bin/bash
# Set up (or bring up to date) the VPN VPS's caching resolver. Safe to repeat. A failure leaves the VPS asking 8.8.8.8
# directly as before, so it is a warning, not an error.
#   vpn_guest_dns <vps>
vpn_guest_dns() {
  local vps="${1:?vps}"
  vpn_guest_dns_script | incus exec "$vps" -- sh -s \
    || echo "WARNING: the DNS cache inside $vps was not set up; it keeps asking 8.8.8.8 directly."
  return 0
}
