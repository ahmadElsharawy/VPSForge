#!/bin/bash
# Print the tunnel watchdog that runs inside a VPS. A client that reconnects while the server still holds its old
# connection (router reboot, new WAN address) is refused the port. OpenSSH with ExitOnForwardFailure retries, but
# Dropbear's dbclient without it stays connected with no tunnel, for ever. So a tunnel login that is still connected on
# two looks while its port is closed is cut, and the client's own loop connects again.
#   tunnel_watch_script
tunnel_watch_script() {
  cat <<'EOF_WATCH'
#!/bin/sh
D=/etc/vpsforge-tunnel
seen=""
while :; do
  now=""
  for f in "$D"/*.serve; do
    [ -f "$f" ] || continue
    port=${f##*/}
    port=${port%.serve}
    # the port is listening (state 0A): the tunnel works
    grep -qs "^ *[0-9]*: [0-9A-F]*:$(printf '%04X' "$port") [0-9A-F]*:0000 0A " /proc/net/tcp /proc/net/tcp6 && continue
    uid=$(id -u "vftun$port" 2>/dev/null) || continue
    # processes of this tunnel's login (it has no shell: they are its ssh connections)
    for s in $(grep -ls "^Uid:[[:space:]]*$uid[[:space:]]" /proc/[0-9]*/status); do
      pid=${s#/proc/}
      pid=${pid%/status}
      case " $seen " in
        *" $pid "*) kill "$pid" 2>/dev/null ;;
        *) now="$now $pid" ;;
      esac
    done
  done
  seen=$now
  sleep 10
done
EOF_WATCH
}
