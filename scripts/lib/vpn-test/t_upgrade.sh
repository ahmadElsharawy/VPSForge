# A VPN made by an older version (old apply.sh, old Hysteria2 service) gets the new settings from the update's refresh.
t_upgrade() {
  incus exec "$S" -- sh -c 'sed -i "/GODEBUG/d" /etc/systemd/system/vpsforge-hy2.service; echo "# old copy" >> /etc/vpsforge-vpn/apply.sh; rm -f /etc/vpsforge-vpn/applied.sig; systemctl daemon-reload; systemctl restart vpsforge-hy2' </dev/null || return 1
  vpn_guest_scripts_refresh </dev/null
  incus exec "$S" -- sh -c 'tr "\0" "\n" < /proc/$(pgrep -x hysteria | head -1)/environ | grep -q "^GODEBUG=cpu.aes=off"' </dev/null
}
