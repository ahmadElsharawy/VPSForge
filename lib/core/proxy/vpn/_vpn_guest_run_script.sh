#!/bin/bash
# Run one of the VPN scripts inside a VPS (apply.sh, check.sh) with the settings they all need:
# host IP, ports, SNI and which of WireGuard / AmneziaWG / sing-box (Reality, TLS+Vision) are on.
#   _vpn_guest_run_script <vps> <script.sh> [arg]
_vpn_guest_run_script() {
  local vps="${1:?vps}" script="${2:?script}"
  [ -n "${PUBLIC_IP:-}" ] || get_public_ip >/dev/null 2>&1
  incus exec "$vps" --env HOST_IP="${PUBLIC_IP:-}" --env PORT="$(vpn_inner_port "$vps")" --env SNI="$(vpn_get_sni "$vps")" --env API="$VPN_API_PORT" \
    --env TLS_PORT="$VPN_TLS_INNER_PORT" --env HY_PORT="$VPN_HY_INNER_PORT" --env HY_API="$VPN_HY_API_PORT" --env HY_MASQ="$VPN_HY_MASQUERADE_URL" \
    --env WG_PORT="$(if [ -n "$(vpn_get_wg_port "$vps")" ]; then echo "$VPN_WG_INNER_PORT"; fi)" \
    --env AWG_PORT="$(if [ -n "$(vpn_get_awg_port "$vps")" ]; then echo "$VPN_AWG_INNER_PORT"; fi)" \
    --env SB_PORT="$(if [ -n "$(vpn_get_sb_port "$vps")" ]; then echo "$VPN_SB_INNER_PORT"; fi)" \
    --env SBTLS_PORT="$(if [ -n "$(vpn_get_sbtls_port "$vps")" ]; then echo "$VPN_SBTLS_INNER_PORT"; fi)" \
    -- sh "$VPN_GUEST_DIR/$script" ${3:+"$3"} </dev/null
}
