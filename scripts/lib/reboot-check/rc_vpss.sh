#!/bin/bash
# State of every VPS: its status, address and VPN ports (one `incus list`), and for each running one the
# common probe (one `incus exec`).
rc_vpss() {
  local list name status
  list=$(incus list --format json 2>/dev/null | python3 -c '
import json, sys
for c in json.load(sys.stdin):
    conf = c.get("config") or {}
    ips = []
    for dev, net in sorted(((c.get("state") or {}).get("network") or {}).items()):
        if dev == "eth0":
            ips = [a["address"] for a in net.get("addresses", []) if a.get("family") == "inet"]
    ports = ",".join("%s=%s" % (k.rsplit(".", 1)[1], v) for k, v in sorted(conf.items()) if k.startswith("user.vpsforge.vpn"))
    print("%s|%s|ip=%s %s" % (c["name"], c.get("status"), ",".join(ips), ports))
') || { echo "incus| the VPS list could not be read"; return 0; }
  while IFS='|' read -r name status rest; do
    [ -n "$name" ] || continue
    echo "vps $name| status $status"
    echo "vps $name| setup ${rest%$'\r'}"
    [ "$status" = Running ] || continue
    { incus exec "$name" -- sh -c "$(rc_probe)" </dev/null || echo "could not be read inside"; } | sed "s/^/vps $name| /"
  done <<< "$list"
  return 0
}
