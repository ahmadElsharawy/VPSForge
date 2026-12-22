#!/bin/bash
# Print the POSIX sh setup for Linux, macOS and OpenWrt. The VPS keeps this text and hands it out on "linux".
# It contains a key that can ONLY open one tunnel port, so it is safe to give to someone else.
#   tunnel_access_linux_script <ssh_user> <server_ip> <ssh_port> <tunnel_port> <local_port> <private_key_file>
tunnel_access_linux_script() {
  local user="${1:?user}" host="${2:?host}" sshport="${3:?port}" tport="${4:?tunnel port}" lport="${5:?local port}" keyfile="${6:?key file}"
  local block key
  key=$(cat "$keyfile")

  # The words in @...@ are replaced below; the text is quoted so nothing is expanded by bash.
  block=$(cat <<'EOF2'
#!/bin/sh
set -eu
ID='@ID@'
HOST='@HOST@'
SSHPORT='@SSHPORT@'
TPORT='@TPORT@'
LPORT='@LPORT@'
TARGET='@TARGET@'
KEY_DIR="${HOME:-/root}/.ssh"
KEY="$KEY_DIR/vpsforge_$ID"
DBKEY="$KEY.dropbear"
RUN="$KEY_DIR/vpsforge_tunnel_$ID.sh"
PIDF="$KEY_DIR/vpsforge_tunnel_$ID.pid"
LOGF="$KEY_DIR/vpsforge_tunnel_$ID.log"

mkdir -p "$KEY_DIR"
chmod 700 "$KEY_DIR" 2>/dev/null || true
umask 077
cat <<'VPSFORGE_KEY_EOF' > "$KEY"
@KEY@
VPSFORGE_KEY_EOF
chmod 600 "$KEY"
umask 022

MODE=""
SSH_BIN=""
if command -v ssh >/dev/null 2>&1 && ssh -V 2>&1 | grep -qi openssh; then
  MODE="openssh"
  SSH_BIN=$(command -v ssh)
elif command -v dbclient >/dev/null 2>&1; then
  MODE="dropbear"
  SSH_BIN=$(command -v dbclient)
elif command -v ssh >/dev/null 2>&1; then
  SSH_BIN=$(command -v ssh)
  if ssh -V 2>&1 | grep -qi dropbear; then
    MODE="dropbear"
  else
    MODE="openssh"
  fi
else
  echo "ERROR: neither ssh (OpenSSH) nor dbclient (Dropbear) was found." >&2
  exit 1
fi

if [ "$MODE" = "dropbear" ]; then
  # Recent Dropbear reads OpenSSH keys itself; convert only when dropbearconvert exists.
  if ! command -v dropbearconvert >/dev/null 2>&1; then
    DBKEY="$KEY"
  else
  rm -f "$DBKEY"
  umask 077
  dropbearconvert openssh dropbear "$KEY" "$DBKEY" >/dev/null || { echo "ERROR: dropbearconvert failed." >&2; exit 1; }
  chmod 600 "$DBKEY"
  umask 022
  fi
  # Exit when the server refuses the port (it may still hold the old connection): without this dbclient
  # stays connected with no tunnel and is never started again.
  DBOPT=""
  DBPLIST=""
  if "$SSH_BIN" -o help 2>&1 | grep -qi exitonforwardfailure; then
    DBOPT="-o ExitOnForwardFailure=yes"
    DBPLIST="<string>-o</string><string>ExitOnForwardFailure=yes</string>"
  fi
fi

INSTALLED=""
if [ -f /etc/rc.common ] && [ -f /lib/functions/procd.sh ] && [ "$(id -u)" -eq 0 ]; then
  INIT="/etc/init.d/vpsforge-tunnel-$ID"
  if [ "$MODE" = "dropbear" ]; then
    cat <<VPSFORGE_UNIT_EOF > "$INIT"
#!/bin/sh /etc/rc.common
START=99
STOP=10
USE_PROCD=1

start_service()
{
  procd_open_instance
  procd_set_param command "$SSH_BIN" -y -N -K 30 -i "$DBKEY" $DBOPT -R "0.0.0.0:$TPORT:localhost:$LPORT" -p "$SSHPORT" "$TARGET"
  procd_set_param respawn 3600 5 0
  procd_close_instance
}
VPSFORGE_UNIT_EOF
  else
    cat <<VPSFORGE_UNIT_EOF > "$INIT"
#!/bin/sh /etc/rc.common
START=99
STOP=10
USE_PROCD=1

start_service()
{
  procd_open_instance
  procd_set_param command "$SSH_BIN" -N -i "$KEY" -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -o ExitOnForwardFailure=yes -R "0.0.0.0:$TPORT:localhost:$LPORT" -p "$SSHPORT" "$TARGET"
  procd_set_param respawn 3600 5 0
  procd_close_instance
}
VPSFORGE_UNIT_EOF
  fi
  chmod 755 "$INIT"
  "$INIT" enable
  "$INIT" restart
  INSTALLED="procd ($INIT)"
elif command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
  if [ "$MODE" = "dropbear" ]; then
    EXEC_CMD="\"$SSH_BIN\" -y -N -K 30 -i \"$DBKEY\" $DBOPT -R 0.0.0.0:$TPORT:localhost:$LPORT -p $SSHPORT $TARGET"
  else
    EXEC_CMD="\"$SSH_BIN\" -N -i \"$KEY\" -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -o ExitOnForwardFailure=yes -R 0.0.0.0:$TPORT:localhost:$LPORT -p $SSHPORT $TARGET"
  fi
  if [ "$(id -u)" -eq 0 ]; then
    UNIT="/etc/systemd/system/vpsforge-tunnel-$ID.service"
    cat <<VPSFORGE_UNIT_EOF > "$UNIT"
[Unit]
Description=VPSForge reverse tunnel $HOST:$TPORT
After=network-online.target
Wants=network-online.target

[Service]
Type=simple
ExecStart=$EXEC_CMD
Restart=always
RestartSec=5

[Install]
WantedBy=multi-user.target
VPSFORGE_UNIT_EOF
    systemctl daemon-reload
    systemctl enable "vpsforge-tunnel-$ID.service" >/dev/null 2>&1 || true
    systemctl restart "vpsforge-tunnel-$ID.service"
    INSTALLED="systemd (vpsforge-tunnel-$ID.service)"
  elif systemctl --user show-environment >/dev/null 2>&1; then
    UDIR="${HOME:-/root}/.config/systemd/user"
    mkdir -p "$UDIR"
    UNIT="$UDIR/vpsforge-tunnel-$ID.service"
    cat <<VPSFORGE_UNIT_EOF > "$UNIT"
[Unit]
Description=VPSForge reverse tunnel $HOST:$TPORT
After=network-online.target

[Service]
Type=simple
ExecStart=$EXEC_CMD
Restart=always
RestartSec=5

[Install]
WantedBy=default.target
VPSFORGE_UNIT_EOF
    systemctl --user daemon-reload
    systemctl --user enable "vpsforge-tunnel-$ID.service" >/dev/null 2>&1 || true
    systemctl --user restart "vpsforge-tunnel-$ID.service"
    INSTALLED="systemd --user (vpsforge-tunnel-$ID.service)"
  fi
elif [ "$(uname -s)" = "Darwin" ] && command -v launchctl >/dev/null 2>&1; then
  LDIR="${HOME:-/root}/Library/LaunchAgents"
  mkdir -p "$LDIR"
  PLIST="$LDIR/com.vpsforge.tunnel.$ID.plist"
  if [ "$MODE" = "dropbear" ]; then
    cat <<VPSFORGE_UNIT_EOF > "$PLIST"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>com.vpsforge.tunnel.$ID</string>
  <key>ProgramArguments</key>
  <array>
    <string>$SSH_BIN</string>
    <string>-y</string>
    <string>-N</string>
    <string>-K</string><string>30</string>
    <string>-i</string><string>$DBKEY</string>
    $DBPLIST
    <string>-R</string><string>0.0.0.0:$TPORT:localhost:$LPORT</string>
    <string>-p</string><string>$SSHPORT</string>
    <string>$TARGET</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>5</integer>
</dict>
</plist>
VPSFORGE_UNIT_EOF
  else
    cat <<VPSFORGE_UNIT_EOF > "$PLIST"
<?xml version="1.0" encoding="UTF-8"?>
<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
<plist version="1.0">
<dict>
  <key>Label</key><string>com.vpsforge.tunnel.$ID</string>
  <key>ProgramArguments</key>
  <array>
    <string>$SSH_BIN</string>
    <string>-N</string>
    <string>-i</string><string>$KEY</string>
    <string>-o</string><string>BatchMode=yes</string>
    <string>-o</string><string>StrictHostKeyChecking=accept-new</string>
    <string>-o</string><string>ServerAliveInterval=30</string>
    <string>-o</string><string>ServerAliveCountMax=3</string>
    <string>-o</string><string>ExitOnForwardFailure=yes</string>
    <string>-R</string><string>0.0.0.0:$TPORT:localhost:$LPORT</string>
    <string>-p</string><string>$SSHPORT</string>
    <string>$TARGET</string>
  </array>
  <key>RunAtLoad</key><true/>
  <key>KeepAlive</key><true/>
  <key>ThrottleInterval</key><integer>5</integer>
</dict>
</plist>
VPSFORGE_UNIT_EOF
  fi
  launchctl bootout "gui/$(id -u)" "$PLIST" 2>/dev/null || launchctl unload "$PLIST" 2>/dev/null || true
  launchctl bootstrap "gui/$(id -u)" "$PLIST" 2>/dev/null || launchctl load -w "$PLIST"
  INSTALLED="launchd ($PLIST)"
fi

if [ -z "$INSTALLED" ]; then
  if [ "$MODE" = "dropbear" ]; then
    cat <<VPSFORGE_UNIT_EOF > "$RUN"
#!/bin/sh
child=""
trap '[ -n "\$child" ] && kill "\$child" 2>/dev/null; exit 0' TERM INT
while true; do
  "$SSH_BIN" -y -N -K 30 -i "$DBKEY" $DBOPT -R "0.0.0.0:$TPORT:localhost:$LPORT" -p "$SSHPORT" "$TARGET" &
  child=\$!
  wait "\$child" || true
  sleep 5
done
VPSFORGE_UNIT_EOF
  else
    cat <<VPSFORGE_UNIT_EOF > "$RUN"
#!/bin/sh
child=""
trap '[ -n "\$child" ] && kill "\$child" 2>/dev/null; exit 0' TERM INT
while true; do
  "$SSH_BIN" -N -i "$KEY" -o BatchMode=yes -o StrictHostKeyChecking=accept-new -o ServerAliveInterval=30 -o ServerAliveCountMax=3 -o ExitOnForwardFailure=yes -R "0.0.0.0:$TPORT:localhost:$LPORT" -p "$SSHPORT" "$TARGET" &
  child=\$!
  wait "\$child" || true
  sleep 5
done
VPSFORGE_UNIT_EOF
  fi
  chmod 700 "$RUN"
  if [ -f "$PIDF" ]; then
    oldpid=$(cat "$PIDF" 2>/dev/null || true)
    [ -n "$oldpid" ] && kill "$oldpid" 2>/dev/null || true
  fi
  if command -v nohup >/dev/null 2>&1; then
    nohup "$RUN" </dev/null >"$LOGF" 2>&1 &
  else
    "$RUN" </dev/null >"$LOGF" 2>&1 &
  fi
  echo $! > "$PIDF"
  INSTALLED="background loop ($RUN)"
fi

echo "Done. The tunnel is ON ($INSTALLED, client: $MODE)."
EOF2
)
  block="${block//@ID@/$(tunnel_windows_id "$host" "$sshport" "$tport")}"
  block="${block//@HOST@/$host}"
  block="${block//@TPORT@/$tport}"
  block="${block//@LPORT@/$lport}"
  block="${block//@SSHPORT@/$sshport}"
  block="${block//@TARGET@/${user}@${host}}"
  block="${block//@KEY@/$key}"
  echo "$block"
}
