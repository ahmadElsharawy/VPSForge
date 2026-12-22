#!/bin/bash
# Bigger UDP/TCP socket buffers (16 MB), the fq queue and the other network settings of HOST_NET_SET / HOST_NET_MIN (TCP Fast Open,
# MTU probing, no slow start after idle, bigger backlogs) on the host, for VPN traffic (Hysteria2/WireGuard/AmneziaWG
# need big UDP buffers). A value that is already bigger is kept, and every value that changes is first saved by
# _record_pre_install_sysctl, so "vpsforge uninstall" puts it back. net.core.default_qdisc is global to the host, so it
# is set here; TCP BBR is per network namespace (each VPS has its own), so the VPN script inside the VPS sets it
# and only the tcp_bbr / sch_fq modules are loaded here.
_apply_host_net_sysctl() {
  local key want=16777216 cur pair
  modprobe tcp_bbr >/dev/null 2>&1 || true
  modprobe sch_fq >/dev/null 2>&1 || true
  {
    for key in net.core.rmem_max net.core.wmem_max net.ipv4.tcp_rmem net.ipv4.tcp_wmem; do
      case "$key" in
        net.core.*) cur=$(sysctl -n "$key" 2>/dev/null) ;;
        *) cur=$(sysctl -n "$key" 2>/dev/null | awk '{ print $3 }') ;;
      esac
      [[ "$cur" =~ ^[0-9]+$ ]] || continue
      if [ "$cur" -ge "$want" ]; then
        # already big enough: keep it as it is, only make sure a reboot does not lower it
        [ -f "$PRE_INSTALL_DIR/sysctl.orig" ] && grep -q "^${key}=" "$PRE_INSTALL_DIR/sysctl.orig" || continue
        cur="$want"
      else
        _record_pre_install_sysctl "$key"
      fi
      case "$key" in
        net.ipv4.tcp_rmem) echo "$key=4096 131072 $want" ;;
        net.ipv4.tcp_wmem) echo "$key=4096 65536 $want" ;;
        *) echo "$key=$want" ;;
      esac
    done
    if [ "$(sysctl -n net.core.default_qdisc 2>/dev/null)" != "fq" ] || grep -q "^net.core.default_qdisc=" "$PRE_INSTALL_DIR/sysctl.orig" 2>/dev/null; then
      _record_pre_install_sysctl net.core.default_qdisc
      echo "net.core.default_qdisc=fq"
    fi
    # the settings that used to be set by hand on every server: now part of VPSForge, so a new or reinstalled server is as fast as the old ones
    for pair in $HOST_NET_SET $HOST_NET_MIN; do
      key="${pair%%=*}"; want="${pair#*=}"
      cur=$(sysctl -n "$key" 2>/dev/null | tr '\t' ' ') || continue
      [ -n "$cur" ] || continue   # this kernel has no such setting
      case " $HOST_NET_MIN " in
        *" $pair "*) [[ "$cur" =~ ^[0-9]+$ ]] && [ "$cur" -ge "$want" ] && continue ;;   # already big enough: keep it
      esac
      _record_pre_install_sysctl "$key"
      echo "$key=${want//,/ }"
    done
  } > "$HOST_SYSCTL_DIR/99-vpsforge-net.conf"
  sysctl -p "$HOST_SYSCTL_DIR/99-vpsforge-net.conf" >/dev/null 2>&1 || true
}
