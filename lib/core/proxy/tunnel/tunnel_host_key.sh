#!/bin/bash
# Print the SSH host key of a VPS as "ssh-ed25519 AAAA..." (public), so a router can check it talks to the right server.
#   tunnel_host_key <vps>
tunnel_host_key() {
  local vps="${1:?vps}"
  incus exec "$vps" -- cat /etc/ssh/ssh_host_ed25519_key.pub </dev/null 2>/dev/null | awk '$1 == "ssh-ed25519" { print $1, $2; exit }'
}
