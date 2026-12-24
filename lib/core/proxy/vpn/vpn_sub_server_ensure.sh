#!/bin/bash
# Make sure the permanent web server of one VPN runs INSIDE its container (systemd service
# vpsforge-vpnsub-<port> in the guest, starts again after a reboot) on TCP <VPN port + 1>.
# The host runs no VPN service: it only forwards the public port into the container (incus proxy)
# and keeps the subscription files in $VPN_SUB_DIR, which the container sees through an incus disk device.
# It runs every 5 minutes for every VPN: when all of it is in place nothing is touched, so a link that is being opened is not cut.
#   vpn_sub_server_ensure <vps>
vpn_sub_server_ensure() {
  local vps="${1:?vps}" ext port dir guest_dir unit file helper certdir want unit_text u sig
  ext=$(vpn_get_port "$vps")
  [ -n "$ext" ] || return 1
  port=$((ext + 1)); dir="$VPN_SUB_DIR/$ext"; unit="vpsforge-vpnsub-$ext"
  guest_dir="/etc/vpsforge-vpn/sub"
  file="/etc/systemd/system/$unit.service"
  helper="${LIB_DIR:-/opt/vpsforge/lib}/core/proxy/vpn/vpn_sub_server.py"
  [ -f "$helper" ] || { echo "ERROR: $helper is missing."; return 1; }
  mkdir -p "$dir/subs" "$dir/pages" || return 1
  # The container's root is not the host's root (it maps to a high uid): the folder belongs to that uid
  # and is closed to everyone else on the host (700). pages/ and each page folder also belong to it, so the
  # server can delete expired pages. If the uid cannot be found, keep it readable (755).
  u=$(vpn_guest_uid "$vps")
  { if [ "$u" != 0 ]; then chown "$u" "$dir" "$dir/pages" && find "$dir/pages" -mindepth 1 -maxdepth 1 -type d -exec chown "$u" {} + && chmod 700 "$dir"; else chmod 755 "$dir"; fi; } && find "$dir/subs" "$dir/pages" -type d -exec chmod 755 {} + && find "$dir/subs" "$dir/pages" -type f -exec chmod 644 {} + || return 1

  # upgrade from v3.5.1 and older: a short-lived page (vpn_once_server.py) may still hold the port.
  # Stop it and wait until its wrapper has closed ITS firewall opening, so ours below is not removed.
  local old_pids n=0
  old_pids=$(pgrep -f "[v]pn_once_server.py .* $port ")
  if [ -n "$old_pids" ]; then
    kill $old_pids 2>/dev/null
    while pgrep -f "[v]pn_once_server.py .* $port " >/dev/null || pgrep -f "[_] $port .*vpn_once_server.py" >/dev/null; do
      n=$((n + 1)); [ "$n" -ge 20 ] && break
      sleep 0.5
    done
    sleep 1
  fi

  # Old design (service on the host): stop and remove it, so the host runs no VPN service.
  if [ -f "$file" ] || systemctl is-enabled --quiet "$unit" 2>/dev/null; then
    systemctl disable --now "$unit" >/dev/null 2>&1 || true
    rm -f "$file"
    systemctl daemon-reload
  fi
  # The public port may already be forwarded into the container (incus proxy, owned by incusd): that is ours.
  if ss -lntp 2>/dev/null | grep -E ":${port}[[:space:]]" | grep -qv 'incusd'; then
    echo "ERROR: TCP $port is used by another program, so the subscription links cannot be served."
    return 1
  fi

  # Serve the subscription over HTTPS (self-signed, by IP) so the token is not sent in clear. If the
  # certificate cannot be made (no openssl), fall back to plain HTTP rather than failing.
  certdir=$(_vpn_sub_ensure_cert 2>/dev/null || true)
  if [ -n "$certdir" ]; then
    want="ExecStart=/usr/bin/python3 $guest_dir/vpn_sub_server.py $guest_dir/data $port $guest_dir/cert"
  else
    want="ExecStart=/usr/bin/python3 $guest_dir/vpn_sub_server.py $guest_dir/data $port"
  fi

  # The permanent service, inside the container.
  unit_text="[Unit]
Description=VPSForge VPN subscription links (port $port)
After=network-online.target
[Service]
$want
Restart=always
RestartSec=3
[Install]
WantedBy=multi-user.target"

  # All in place already? The guest says what it runs with (sub/ensured) and that it runs and sees the folder.
  sig=$({ printf '%s\n' "$dir" "$unit_text"; cat "$helper"; [ -z "$certdir" ] || cat "$certdir/cert.pem" "$certdir/key.pem"; } | sha256sum | cut -d' ' -f1)
  if [ "$(incus config device get "$vps" vpnsub-pub listen 2>/dev/null)" = "tcp:0.0.0.0:$port" ] \
     && [ "$(incus config device get "$vps" vpnsub-data source 2>/dev/null)" = "$dir" ] \
     && incus exec "$vps" -- sh -c "[ \"\$(cat $guest_dir/ensured 2>/dev/null)\" = $sig ] && [ -d $guest_dir/data/subs ] && systemctl is-active --quiet $unit" </dev/null >/dev/null 2>&1; then
    if ! iptables -C INPUT -p tcp --dport "$port" -j ACCEPT 2>/dev/null; then
      iptables -I INPUT 1 -p tcp --dport "$port" -j ACCEPT
      save_iptables
    fi
    return 0
  fi

  # Files for the guest: the server script, the subscription folder (read and written by VPSForge
  # on the host), and the HTTPS certificate if there is one.
  incus exec "$vps" -- mkdir -p "$guest_dir/data" "$guest_dir/cert" </dev/null || return 1
  incus file push -q "$helper" "$vps$guest_dir/vpn_sub_server.py" || return 1
  incus config device remove "$vps" vpnsub-data >/dev/null 2>&1 || true
  incus config device add "$vps" vpnsub-data disk source="$dir" path="$guest_dir/data" >/dev/null || return 1
  if [ -n "$certdir" ]; then
    incus file push -q "$certdir/cert.pem" "$vps$guest_dir/cert/cert.pem" || return 1
    incus file push -q "$certdir/key.pem" "$vps$guest_dir/cert/key.pem" || return 1
  fi
  printf '%s\n' "$unit_text" | incus exec "$vps" -- sh -c "cat > /etc/systemd/system/$unit.service" || return 1
  incus exec "$vps" -- sh -c "systemctl daemon-reload && systemctl enable $unit >/dev/null 2>&1 && systemctl restart $unit" </dev/null || return 1
  incus exec "$vps" -- systemctl is-active --quiet "$unit" </dev/null || return 1

  # Public port on the host: a plain forward into the container, not a service.
  incus config device remove "$vps" vpnsub-pub >/dev/null 2>&1 || true
  incus config device add "$vps" vpnsub-pub proxy listen="tcp:0.0.0.0:$port" connect="tcp:127.0.0.1:$port" >/dev/null || return 1

  if ! iptables -C INPUT -p tcp --dport "$port" -j ACCEPT 2>/dev/null; then
    iptables -I INPUT 1 -p tcp --dport "$port" -j ACCEPT
    save_iptables
  fi
  printf '%s\n' "$sig" | incus exec "$vps" -- sh -c "cat > $guest_dir/ensured" || true
  return 0
}
