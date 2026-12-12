#!/bin/bash
# Pick the public UDP port for a new WireGuard: the first free port of VPN_WG_PORTS, else <fallback>.
#   _vpn_pick_wg_port <fallback_port>
_vpn_pick_wg_port() {
  # shellcheck disable=SC2086  # VPN_WG_PORTS is a space-separated list
  _vpn_pick_udp_port "${1:?port}" $VPN_WG_PORTS
}
