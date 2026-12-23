#!/bin/bash
# Bigger UDP/TCP socket buffers (16 MB), the fq queue and the other network settings of HOST_NET_SET / HOST_NET_MIN (TCP Fast Open,
# MTU probing, no slow start after idle, bigger backlogs) on the host, for VPN traffic (Hysteria2/WireGuard/AmneziaWG
# need big UDP buffers). A value that is already big enough is kept and written to VPSForge's own file too, so a reboot
# keeps it even when whoever set it (a hand-made file, "sysctl -w") is gone. Every value that changes is first saved by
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
      if [ "$cur" -lt "$want" ]; then
        _record_pre_install_sysctl "$key"
      elif ! grep -q "^${key}=" "$PRE_INSTALL_DIR/sysctl.orig" 2>/dev/null; then
        # already big enough before VPSForge: keep exactly what the host has, but from our own file as well
        echo "$key=$(sysctl -n "$key" 2>/dev/null | tr '\t' ' ')"
        continue
      fi
      case "$key" in
        net.ipv4.tcp_rmem) echo "$key=4096 131072 $want" ;;
        net.ipv4.tcp_wmem) echo "$key=4096 65536 $want" ;;
        *) echo "$key=$want" ;;
      esac
    done
    cur=$(sysctl -n net.core.default_qdisc 2>/dev/null)
    if [ -n "$cur" ]; then
      [ "$cur" = "fq" ] || _record_pre_install_sysctl net.core.default_qdisc
      echo "net.core.default_qdisc=fq"
    fi
    # the settings that used to be set by hand on every server: now part of VPSForge, so a new or reinstalled server is as fast as the old ones
    for pair in $HOST_NET_SET $HOST_NET_MIN; do
      key="${pair%%=*}"; want="${pair#*=}"
      cur=$(sysctl -n "$key" 2>/dev/null | tr '\t' ' ') || continue
      [ -n "$cur" ] || continue   # this kernel has no such setting
      case " $HOST_NET_MIN " in
        *" $pair "*)   # already big enough: keep the host's value, written here so a reboot keeps it too
          if [[ "$cur" =~ ^[0-9]+$ ]] && [ "$cur" -ge "$want" ]; then echo "$key=$cur"; continue; fi ;;
      esac
      _record_pre_install_sysctl "$key"
      echo "$key=${want//,/ }"
    done
  } > "$HOST_SYSCTL_DIR/99-vpsforge-net.conf"
  sysctl -p "$HOST_SYSCTL_DIR/99-vpsforge-net.conf" >/dev/null 2>&1 || true
}
