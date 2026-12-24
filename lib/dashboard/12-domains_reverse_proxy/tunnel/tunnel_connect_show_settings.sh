#!/bin/bash
# Prepare the limited login and show the tunnel connection settings and private key (for a router bot or manual setup).
#   tunnel_connect_show_settings <vps> <server_ip> <ssh_port> <tunnel_port> <local_port>
tunnel_connect_show_settings() {
  local vps="${1:?vps}" host="${2:?host}" sshport="${3:?port}" tport="${4:?tunnel port}" lport="${5:?local port}" key hostkey
  echo
  if ! tunnel_access_prepare "$vps" "$host" "$sshport" "$tport" "$lport"; then
    echo "ERROR: could not prepare the tunnel login inside $vps (is it running, with ssh installed?)."
    return 1
  fi
  key=$(incus exec "$vps" --env TPORT="$tport" -- sh -c 'cat "/etc/vpsforge-tunnel/$TPORT.key"' </dev/null 2>/dev/null)
  if [ -z "$key" ]; then
    echo "ERROR: could not read the tunnel key from $vps."
    return 1
  fi
  echo "  Host:      ${host}"
  echo "  SSH port:  ${sshport}"
  echo "  User:      ${TUNNEL_ACCESS_USER}"
  echo "  -R spec:   0.0.0.0:${tport}:localhost:${lport}"
  hostkey=$(tunnel_host_key "$vps")
  [ -z "$hostkey" ] || echo "  Host key:  ${hostkey}"
  echo "  Private key:"
  echo "------------------------------------------------------------"
  printf '%s\n' "$key"
  echo "------------------------------------------------------------"
  echo "  SAFE TO SHARE: ${TUNNEL_ACCESS_USER} can only open port ${tport} on this VPS (no shell, no other access)."
  return 0
}
