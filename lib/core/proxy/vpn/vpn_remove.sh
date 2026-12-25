#!/bin/bash
# Remove the VPN of a VPS completely: Xray, Hysteria2, sing-box and their files inside it, and the forwards on this server.
# Safe to repeat, and safe on a stopped VPS (only the server side is removed then).
#   vpn_remove <vps>
vpn_remove() {
  local vps="${1:?vps}" ext ip tls_ext hy_ext wg_ext awg_ext sb_ext sbtls_ext
  ext=$(vpn_get_port "$vps")
  hy_ext=$(vpn_get_hy_port "$vps")
  wg_ext=$(vpn_get_wg_port "$vps")
  awg_ext=$(vpn_get_awg_port "$vps")
  sb_ext=$(vpn_get_sb_port "$vps")
  sbtls_ext=$(vpn_get_sbtls_port "$vps")
  ip=$(get_ip "$vps" 2>/dev/null || true)
  if [ -n "$ext" ]; then
    # stop the VPN's web server: its subscription links and QR pages stop working now
    vpn_sub_server_remove "$ext" "$vps"
    [ -n "$ip" ] || ip=$(awk -F'|' -v p="$ext" '$1 == "tcp" && $3 == p && $5 == p { print $4; exit }' "$PORT_FORWARD_RULES_FILE" 2>/dev/null)
    if [ -n "$ip" ]; then
      tls_ext=$((ext + VPN_TLS_PORT_OFFSET))
      port_forward_delete_rule tcp 0.0.0.0 "$ext" "$ip" "$ext"
      port_forward_remove_rule_from_file "$PORT_FORWARD_RULES_FILE" tcp 0.0.0.0 "$ext" "$ip" "$ext"
      port_forward_delete_rule udp 0.0.0.0 "$hy_ext" "$ip" "$VPN_HY_INNER_PORT"
      port_forward_remove_rule_from_file "$PORT_FORWARD_RULES_FILE" udp 0.0.0.0 "$hy_ext" "$ip" "$VPN_HY_INNER_PORT"
      port_forward_delete_rule tcp 0.0.0.0 "$tls_ext" "$ip" "$VPN_TLS_INNER_PORT"
      port_forward_remove_rule_from_file "$PORT_FORWARD_RULES_FILE" tcp 0.0.0.0 "$tls_ext" "$ip" "$VPN_TLS_INNER_PORT"
      if [ -n "$wg_ext" ]; then
        port_forward_delete_rule udp 0.0.0.0 "$wg_ext" "$ip" "$VPN_WG_INNER_PORT"
        port_forward_remove_rule_from_file "$PORT_FORWARD_RULES_FILE" udp 0.0.0.0 "$wg_ext" "$ip" "$VPN_WG_INNER_PORT"
      fi
      if [ -n "$awg_ext" ]; then
        port_forward_delete_rule udp 0.0.0.0 "$awg_ext" "$ip" "$VPN_AWG_INNER_PORT"
        port_forward_remove_rule_from_file "$PORT_FORWARD_RULES_FILE" udp 0.0.0.0 "$awg_ext" "$ip" "$VPN_AWG_INNER_PORT"
      fi
      if [ -n "$sb_ext" ]; then
        port_forward_delete_rule tcp 0.0.0.0 "$sb_ext" "$ip" "$VPN_SB_INNER_PORT"
        port_forward_remove_rule_from_file "$PORT_FORWARD_RULES_FILE" tcp 0.0.0.0 "$sb_ext" "$ip" "$VPN_SB_INNER_PORT"
      fi
      if [ -n "$sbtls_ext" ]; then
        port_forward_delete_rule tcp 0.0.0.0 "$sbtls_ext" "$ip" "$VPN_SBTLS_INNER_PORT"
        port_forward_remove_rule_from_file "$PORT_FORWARD_RULES_FILE" tcp 0.0.0.0 "$sbtls_ext" "$ip" "$VPN_SBTLS_INNER_PORT"
      fi
      save_iptables
    fi
  fi
  vpn_ts_remove "$vps"
  if is_vps_running "$vps"; then
    # the VPN's DNS cache goes too; the VPS asks its usual servers again
    incus exec "$vps" -- sh -c 'rm -f /etc/dnsmasq.d/vpsforge-vpn.conf; if [ -d /run/systemd/system ]; then systemctl disable --now dnsmasq >/dev/null 2>&1; else rc-service dnsmasq stop >/dev/null 2>&1; rc-update del dnsmasq >/dev/null 2>&1; fi; true' >/dev/null 2>&1 || true
    configure_guest_dns "$vps" >/dev/null 2>&1 || true
    incus exec "$vps" --env D="$VPN_GUEST_DIR" -- sh -c '
      systemctl disable --now vpsforge-vpn >/dev/null 2>&1 || true
      systemctl disable --now vpsforge-hy2 >/dev/null 2>&1 || true
      systemctl disable --now vpsforge-wg >/dev/null 2>&1 || true
      systemctl disable --now vpsforge-awg >/dev/null 2>&1 || true
      systemctl disable --now vpsforge-singbox >/dev/null 2>&1 || true
      rc-service vpsforge-singbox stop >/dev/null 2>&1 || true
      rc-update del vpsforge-singbox default >/dev/null 2>&1 || true
      pkill -x sing-box >/dev/null 2>&1 || true
      for ipt in iptables ip6tables; do
        $ipt -t mangle -D OUTPUT -j VPSF_SB >/dev/null 2>&1 || true
        $ipt -t mangle -D PREROUTING -j VPSF_SB >/dev/null 2>&1 || true
        $ipt -t mangle -D PREROUTING -m connmark ! --mark 0 -j CONNMARK --restore-mark >/dev/null 2>&1 || true
        $ipt -t mangle -F VPSF_SB >/dev/null 2>&1 || true
        $ipt -t mangle -X VPSF_SB >/dev/null 2>&1 || true
        $ipt -D OUTPUT -j VPSF_SBB >/dev/null 2>&1 || true
        $ipt -D INPUT -j VPSF_SBI >/dev/null 2>&1 || true
        for c in VPSF_SBB VPSF_SBI; do
          $ipt -F $c >/dev/null 2>&1 || true
          $ipt -X $c >/dev/null 2>&1 || true
        done
      done
      rm -f /etc/systemd/system/vpsforge-singbox.service /etc/init.d/vpsforge-singbox /usr/local/bin/sing-box /etc/sysctl.d/99-vpsforge-vpn.conf
      rm -f /etc/systemd/system/vpsforge-wg.service /etc/systemd/system/vpsforge-awg.service
      ip link del wg0 >/dev/null 2>&1 || true
      ip link del awg0 >/dev/null 2>&1 || true
      pkill -x amneziawg-go >/dev/null 2>&1 || true
      rm -f /var/run/amneziawg/awg0.sock /usr/local/bin/amneziawg-go /usr/local/bin/awg
      rc-service vpsforge-hy2 stop >/dev/null 2>&1 || true
      rc-update del vpsforge-hy2 default >/dev/null 2>&1 || true
      pkill -x hysteria >/dev/null 2>&1 || true
      rc-service vpsforge-vpn stop >/dev/null 2>&1 || true
      rc-update del vpsforge-vpn default >/dev/null 2>&1 || true
      pkill -x xray >/dev/null 2>&1 || true
      rm -f /etc/systemd/system/vpsforge-hy2.service /etc/init.d/vpsforge-hy2 /usr/local/bin/hysteria
      rm -f /etc/systemd/system/vpsforge-vpn.service /etc/init.d/vpsforge-vpn /usr/local/bin/xray
      systemctl daemon-reload >/dev/null 2>&1 || true
      rm -rf "$D"
    ' </dev/null >/dev/null 2>&1 || true
  fi
  if incus config device get "$vps" vpsforge-tun type >/dev/null 2>&1; then
    incus config device remove "$vps" vpsforge-tun >/dev/null 2>&1 || true
  fi
  incus config unset "$vps" user.vpsforge.vpn >/dev/null 2>&1 || true
  incus config unset "$vps" user.vpsforge.vpn_sni >/dev/null 2>&1 || true
  incus config unset "$vps" user.vpsforge.vpn_tls_sni >/dev/null 2>&1 || true
  incus config unset "$vps" user.vpsforge.vpn_hy_sni >/dev/null 2>&1 || true
  incus config unset "$vps" user.vpsforge.vpn_hy_port >/dev/null 2>&1 || true
  incus config unset "$vps" user.vpsforge.vpn_wg_port >/dev/null 2>&1 || true
  incus config unset "$vps" user.vpsforge.vpn_awg_port >/dev/null 2>&1 || true
  incus config unset "$vps" user.vpsforge.vpn_sb_port >/dev/null 2>&1 || true
  incus config unset "$vps" user.vpsforge.vpn_sbtls_port >/dev/null 2>&1 || true
  sync_vps_metadata "$vps" >/dev/null 2>&1 || true
  return 0
}
