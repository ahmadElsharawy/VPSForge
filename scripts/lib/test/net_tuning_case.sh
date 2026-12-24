#!/bin/bash
# Run the real _apply_host_net_sysctl with a fake `sysctl` (some values too low, one already big enough, one bigger, one missing)
# and a temp directory instead of /etc/sysctl.d. NET_TUNING_BIG=1: buffers and queue already set by hand. Prints the file it wrote, then "---orig" and what it saved for uninstall.
net_tuning_case() {
  local d
  d=$(mktemp -d)
  (
    HOST_SYSCTL_DIR="$d"; PRE_INSTALL_DIR="$d/pre"
    modprobe() { :; }
    sysctl() {
      [ "$1" = "-n" ] || return 0
      if [ "${NET_TUNING_BIG:-0}" = 1 ]; then
        case "$2" in
          net.core.rmem_max|net.core.wmem_max) echo 33554432; return 0 ;;
          net.ipv4.tcp_rmem) printf '4096\t131072\t16777216\n'; return 0 ;;
          net.ipv4.tcp_wmem) printf '4096\t16384\t16777216\n'; return 0 ;;
          net.core.default_qdisc) echo fq; return 0 ;;
        esac
      fi
      case "$2" in
        net.ipv4.tcp_fastopen) echo 1 ;;
        net.ipv4.tcp_mtu_probing) echo 0 ;;
        net.ipv4.tcp_slow_start_after_idle) echo 1 ;;
        net.ipv4.tcp_tw_reuse) echo 2 ;;
        net.ipv4.tcp_fin_timeout) echo 60 ;;
        net.ipv4.ip_local_port_range) printf '32768\t60999\n' ;;
        net.core.somaxconn) echo 4096 ;;
        net.ipv4.tcp_max_syn_backlog) echo 128 ;;
        net.core.netdev_max_backlog) echo 50000 ;;
        net.ipv4.tcp_max_tw_buckets) echo ;;
        net.core.rmem_max|net.core.wmem_max) echo 212992 ;;
        net.ipv4.tcp_rmem|net.ipv4.tcp_wmem) printf '4096\t131072\t6291456\n' ;;
        net.core.default_qdisc) echo fq_codel ;;
        *) return 1 ;;
      esac
    }
    _apply_host_net_sysctl
  ) >/dev/null 2>&1
  cat "$d/99-vpsforge-net.conf"; echo "---orig"; cat "$d/pre/sysctl.orig" 2>/dev/null
  rm -rf "$d"
}
