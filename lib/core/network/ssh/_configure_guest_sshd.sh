#!/bin/bash
# Install OpenSSH server inside a guest container if it is missing, then allow root login and start it.
_configure_guest_sshd() {
  local name="$1"
  if ! incus exec "$name" -- sh -c 'command -v sshd >/dev/null 2>&1'; then
    _install_guest_openssh_pkg "$name" || return 1
  fi
  _enable_guest_sshd "$name"
}
