#!/bin/bash
# Succeed when at least one VPS has a VPN with AmneziaWG (so the host needs the AmneziaWG kernel module).
vpn_any_awg() {
  incus list --format json 2>/dev/null | python3 -c '
import json, sys
sys.exit(0 if any((c.get("config") or {}).get("user.vpsforge.vpn_awg_port") for c in json.load(sys.stdin)) else 1)
' 2>/dev/null
}
