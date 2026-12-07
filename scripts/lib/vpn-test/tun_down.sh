#!/bin/bash
# Remove the WireGuard / AmneziaWG test tunnels from the device VPS (and its tun device).
tun_down() {
  in_c 'ip link del wgt 2>/dev/null; ip link del awgt 2>/dev/null; pkill -x amneziawg-go' >/dev/null 2>&1
  incus config device remove "$C" vpnt-tun >/dev/null 2>&1
  return 0
}
