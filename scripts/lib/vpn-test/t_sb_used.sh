#!/bin/bash
# Check that traffic through sing-box is counted for the phone: its used bytes (usage.txt) must grow by
# more than 5 MB after a download through socks port 1083 (the only traffic at that moment).
t_sb_used() {
  local before after
  vpn_guest_check "$S" collect >/dev/null 2>&1
  before=$(vpn_list_devices "$S" | awk -F'|' '$1 == "phone" { print $5 + 0 }')
  in_c 'curl -4 -s -m 60 --socks5-hostname 127.0.0.1:1083 -o /dev/null https://proof.ovh.net/files/100Mb.dat' >/dev/null 2>&1
  vpn_guest_check "$S" collect >/dev/null 2>&1
  after=$(vpn_list_devices "$S" | awk -F'|' '$1 == "phone" { print $5 + 0 }')
  echo "sing-box usage: before=$before after=$after"
  [ "$((after - before))" -gt 5000000 ]
}
