#!/bin/bash
# Create-VPN wizard step 5 of 5: confirm.
vpn_wizard_step_confirm() {
  local answer
  echo
  echo "Step 5 of 5 - Confirm"
  echo "  VPS:          $VW_VPS"
  echo "  Server port:  ${PUBLIC_IP:-SERVER}:$VW_PORT (TCP Reality), Hysteria2 on UDP $(_vpn_pick_hy_port "$VW_PORT"), VLESS+TLS on $((VW_PORT + VPN_TLS_PORT_OFFSET)) (TCP), WireGuard on UDP $(_vpn_pick_wg_port "$VW_PORT"), AmneziaWG on UDP $(_vpn_pick_awg_port "$VW_PORT"), sing-box Reality for routers on TCP $(_vpn_pick_sb_port "$VW_PORT"), sing-box TLS+Vision for routers on TCP $(_vpn_pick_sbtls_port "$VW_PORT"), QR page on $((VW_PORT + 1))"
  echo "  SNI:          Reality $VW_SNI | TLS $VW_TLS_SNI | Hysteria2 $VW_HY_SNI"
  echo "  Type:         5 protocols per device: VLESS+Reality, VLESS+TLS, Hysteria2, WireGuard and AmneziaWG"
  echo "  Tailscale:    $([ "$VW_TS" = y ] && echo "yes, an exit node (sign-in link at the end)" || echo no)"
  read -r -p "Create the VPN? [Y/n, 0=Back]: " answer </dev/tty
  [ "$answer" = "0" ] && return "$WIZARD_BACK"
  [[ "${answer,,}" =~ ^n ]] && return 1
  return 0
}
