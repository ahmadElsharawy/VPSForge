#!/bin/bash
# Extra choices for a tunnel: try it once, take access back with a new key, remove a computer setup.
#   tunnel_connect_more_menu <vps> <server_ip> <ssh_port> <tunnel_port> <local_port>
tunnel_connect_more_menu() {
  local vps="${1:?vps}" host="${2:?host}" sshport="${3:?port}" tport="${4:?tunnel port}" lport="${5:?local port}" choice id keypath
  echo
  echo "1) Try it once (any system, stops when you close the window)"
  echo "2) New key: every setup made before stops working (take access back)"
  echo "3) Remove the Windows setup from a computer"
  echo "4) Remove the Linux / macOS / OpenWrt setup from a computer"
  echo "0) Back"
  read -r -p "Choice [0=Back]: " choice </dev/tty
  case "$choice" in
    1)
      echo
      if ! tunnel_access_prepare "$vps" "$host" "$sshport" "$tport" "$lport"; then
        echo "ERROR: could not prepare the tunnel login inside $vps (is it running, with ssh installed?)."
        return 1
      fi
      id=$(tunnel_windows_id "$host" "$sshport" "$tport")
      keypath="~/.ssh/vpsforge_${id}"
      echo "  Paste this in a terminal or PowerShell:"
      echo
      echo "  ssh -N -i ${keypath} -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o ServerAliveInterval=30 -o ExitOnForwardFailure=yes -R 0.0.0.0:${tport}:localhost:${lport} -p ${sshport} ${TUNNEL_ACCESS_USER}@${host}"
      echo
      echo "  Key file: ${keypath} (mode 600; copy the key from 'Show settings' if not installed yet)."
      echo "  SAFE TO SHARE: ${TUNNEL_ACCESS_USER} can only open port ${tport} on this VPS (no shell, no other access)."
      ;;
    2)
      read -r -p "This cuts off every setup (Windows, Linux, macOS, router) already installed for this tunnel. Continue? [y/N]: " choice </dev/tty || choice=n
      if [[ "${choice,,}" =~ ^y ]]; then
        if ! tunnel_access_prepare "$vps" "$host" "$sshport" "$tport" "$lport" renew; then
          echo "ERROR: could not renew the tunnel key inside $vps (is it running, with ssh installed?)."
          return 1
        fi
        echo
        echo "  New key installed. Older Windows, Linux, macOS and router setups no longer work."
        echo
        echo "  Windows (PowerShell):"
        echo "  ssh -T -o LogLevel=ERROR -o StrictHostKeyChecking=accept-new -p ${sshport} ${TUNNEL_ACCESS_USER}@${host} | Out-String | iex"
        echo
        echo "  Linux / macOS:"
        echo "  ssh -T -o StrictHostKeyChecking=accept-new -p ${sshport} ${TUNNEL_ACCESS_USER}@${host} linux | sh"
        echo
        echo "  When it asks for a password, type:   ${TUNNEL_ACCESS_PASS}"
        echo "  For a router bot, choose 'Show settings' to copy the new private key."
      else
        echo "Cancelled."
      fi
      ;;
    3)
      echo
      echo "  Paste this line in PowerShell on that computer:"
      print_windows_tunnel_remove "$(tunnel_access_user "$tport")" "$host" "$sshport" "$tport" "$lport"
      ;;
    4)
      echo
      echo "  Paste this line in a terminal on that computer (or OpenWrt router):"
      print_linux_tunnel_remove "$(tunnel_access_user "$tport")" "$host" "$sshport" "$tport" "$lport"
      ;;
  esac
}
