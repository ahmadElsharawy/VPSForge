#!/bin/bash
# Put the cloud metadata DROP on the first line of FORWARD, above every ACCEPT, removing any older copy.
# Call it after the last ACCEPT is inserted: the first matching rule wins, so a DROP below an ACCEPT does nothing.
_block_cloud_metadata() {
  local rule="-i incusbr0 -d 169.254.169.254 -j DROP" rule6="-i incusbr0 -d fd00:ec2::254 -j DROP"

  while iptables -D FORWARD $rule 2>/dev/null; do :; done
  iptables -I FORWARD 1 $rule

  command -v ip6tables >/dev/null 2>&1 || return 0
  while ip6tables -D FORWARD $rule6 2>/dev/null; do :; done
  ip6tables -I FORWARD 1 $rule6 2>/dev/null || true
}
