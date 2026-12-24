#!/bin/bash
# Put the tunnel watchdog (tunnel_watch_script) inside a VPS and keep it running, also after a reboot.
# Restarted only when it changed or is not running.
#   tunnel_watch_install <vps>
tunnel_watch_install() {
  local vps="${1:?vps}"
  tunnel_watch_script | incus exec "$vps" -- sh -c '
    f=/etc/vpsforge-tunnel/watch.sh
    mkdir -p /etc/vpsforge-tunnel && chmod 755 /etc/vpsforge-tunnel || exit 1
    cat > "$f.new" || exit 1
    changed=1
    cmp -s "$f.new" "$f" && changed=0
    mv -f "$f.new" "$f" || exit 1
    if command -v systemctl >/dev/null 2>&1 && [ -d /run/systemd/system ]; then
      unit=/etc/systemd/system/vpsforge-tunnel-watch.service
      if [ ! -f "$unit" ]; then
        printf "%s\n" "[Unit]" "Description=VPSForge tunnel watchdog" "[Service]" "ExecStart=/bin/sh $f" \
          "Restart=always" "[Install]" "WantedBy=multi-user.target" > "$unit"
        systemctl daemon-reload
        changed=1
      fi
      systemctl enable vpsforge-tunnel-watch >/dev/null 2>&1
      if [ "$changed" = 1 ] || ! systemctl is-active --quiet vpsforge-tunnel-watch; then systemctl restart vpsforge-tunnel-watch; fi
    elif command -v rc-service >/dev/null 2>&1; then
      svc=/etc/init.d/vpsforge-tunnel-watch
      if [ ! -f "$svc" ]; then
        printf "%s\n" "#!/sbin/openrc-run" "command=/bin/sh" "command_args=$f" "supervisor=supervise-daemon" > "$svc"
        chmod 755 "$svc"
        changed=1
      fi
      rc-update add vpsforge-tunnel-watch default >/dev/null 2>&1
      if [ "$changed" = 1 ] || ! rc-service vpsforge-tunnel-watch status >/dev/null 2>&1; then rc-service vpsforge-tunnel-watch restart >/dev/null 2>&1; fi
    else
      pkill -f "^sh $f" 2>/dev/null
      nohup sh "$f" >/dev/null 2>&1 &
    fi
  ' >/dev/null 2>&1
}
