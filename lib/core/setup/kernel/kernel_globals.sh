#!/bin/bash
# Host network tuning that VPSForge applies (see _apply_host_net_sysctl). These are the settings that were set by hand on every
# VPSForge server (99-perf.conf / 99-perf2.conf) and were lost whenever a server was formatted, reinstalled or newly created.
#   HOST_NET_SET   key=value set exactly (a comma in a value stands for a space: a port range)
#   HOST_NET_MIN   key=value raised to at least this; a bigger value already on the host is kept
HOST_SYSCTL_DIR="${HOST_SYSCTL_DIR:-/etc/sysctl.d}"
HOST_NET_SET="net.ipv4.tcp_fastopen=3 net.ipv4.tcp_mtu_probing=1 net.ipv4.tcp_slow_start_after_idle=0 net.ipv4.tcp_tw_reuse=1 net.ipv4.tcp_fin_timeout=15 net.ipv4.ip_local_port_range=1024,65535"
HOST_NET_MIN="net.core.somaxconn=4096 net.ipv4.tcp_max_syn_backlog=8192 net.core.netdev_max_backlog=16384 net.ipv4.tcp_max_tw_buckets=1440000"
# zram swap on the host (see _ensure_host_zram). The three can be pointed at a temp folder by the tests.
ZRAM_SCRIPT="${ZRAM_SCRIPT:-/usr/local/sbin/vpsforge-zram.sh}"
ZRAM_UNIT="${ZRAM_UNIT:-/etc/systemd/system/vpsforge-zram.service}"
ZRAM_SYS_DIR="${ZRAM_SYS_DIR:-/sys/block}"
