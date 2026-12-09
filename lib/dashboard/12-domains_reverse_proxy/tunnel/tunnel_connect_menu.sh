#!/bin/bash
# Ask which computer runs the site and show only what that computer needs.
#   tunnel_connect_menu <vps> <server_ip> <ssh_port> <tunnel_port> <local_port>
tunnel_connect_menu() {
  local vps="${1:?vps}" host="${2:?host}" sshport="${3:-}" tport="${4:?tunnel port}" lport="${5:?local port}" choice
  [ -n "$sshport" ] || sshport=$(get_port "$(get_ip "$vps" 2>/dev/null)" 2>/dev/null || true)
  [ -n "$sshport" ] || sshport=22
  while true; do
    echo
    echo "Which computer runs your site (port ${lport})?"
    echo "1) Windows         one line, set up once, runs by itself  (recommended)"
    echo "2) Linux / macOS   one line, set up once, runs by itself (Linux, macOS, OpenWrt)"
    echo "3) More            try once, new key, remove from a computer"
    echo "4) Show settings   host, SSH port, user, -R spec, private key (for a router bot)"
    echo "0) Done"
    read -r -p "Choice [0=Done]: " choice </dev/tty
    case "$choice" in
      0|"") return 0 ;;
      1) tunnel_connect_show_line "$vps" "$host" "$sshport" "$tport" "$lport" ;;
      2) tunnel_connect_show_linux_line "$vps" "$host" "$sshport" "$tport" "$lport" ;;
      3) tunnel_connect_more_menu "$vps" "$host" "$sshport" "$tport" "$lport" ;;
      4) tunnel_connect_show_settings "$vps" "$host" "$sshport" "$tport" "$lport" ;;
      *) echo "Invalid option." ;;
    esac
  done
}
