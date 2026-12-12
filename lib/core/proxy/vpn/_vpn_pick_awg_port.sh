#!/bin/bash
# Pick the public UDP port for a new AmneziaWG: the first free port of VPN_AWG_PORTS, else <fallback>.
#   _vpn_pick_awg_port <fallback_port>
_vpn_pick_awg_port() {
  # shellcheck disable=SC2086  # VPN_AWG_PORTS is a space-separated list
  _vpn_pick_udp_port "${1:?port}" $VPN_AWG_PORTS
}
