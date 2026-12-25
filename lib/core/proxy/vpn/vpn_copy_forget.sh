#!/bin/bash
# A copy of a VPS (a clone, or a backup restored beside its original) must not keep the original's VPN: its public
# ports, subscription folder and services belong to the original. Run on the stopped copy, before its first start; once it
# runs, vpn_remove takes the files out of it (with no ports saved here it touches nothing of the original on this server).
#   vpn_copy_forget <vps>
vpn_copy_forget() {
  local vps="${1:?vps}" ext key svc
  ext=$(vpn_get_port "$vps")
  vpn_sub_devices_detach "$vps"
  # its Tailscale would sign in as the original: the same machine twice
  if [ "$(incus config get "$vps" user.vpsforge.vpn_ts 2>/dev/null)" = 1 ]; then
    incus file delete "$vps/var/lib/tailscale/tailscaled.state" >/dev/null 2>&1 || true
  fi
  for key in vpn vpn_sni vpn_tls_sni vpn_hy_sni vpn_hy_port vpn_wg_port vpn_awg_port vpn_sb_port vpn_sbtls_port; do
    incus config unset "$vps" "user.vpsforge.$key" >/dev/null 2>&1 || true
  done
  # the copy is stopped (incus exec would fail): remove the services' boot links directly
  for svc in vpsforge-vpn vpsforge-hy2 vpsforge-wg vpsforge-awg vpsforge-singbox ${ext:+"vpsforge-vpnsub-$ext"}; do
    incus file delete "$vps/etc/systemd/system/multi-user.target.wants/$svc.service" >/dev/null 2>&1 || true
  done
  [ -z "$ext" ] || incus file delete "$vps/etc/systemd/system/vpsforge-vpnsub-$ext.service" >/dev/null 2>&1 || true
  return 0
}
