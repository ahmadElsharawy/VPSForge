#!/bin/bash
# State of the server itself: kernel, VPSForge's modules and kernel settings, swap, incus and its own tables,
# plus the common probe (processes, units, ports, rules).
rc_host() {
  local etc="${RC_ETC:-/etc}" sys="${RC_SYS:-/sys}" m k v
  {
    echo "kernel $(uname -r)"
    for m in $(cat "$etc"/modules-load.d/vpsforge*.conf 2>/dev/null); do
      if [ -d "$sys/module/$m" ]; then echo "module $m loaded"; else echo "module $m missing"; fi
    done
    # every setting VPSForge wrote, read from the running kernel
    for k in $(cat "$etc"/sysctl.d/99-vpsforge*.conf 2>/dev/null | awk -F= '/^[a-z]/ { print $1 }'); do
      v=$(sysctl -n "$k" 2>/dev/null) && echo "sysctl $k=$v"
    done
    command -v swapon >/dev/null 2>&1 && swapon --noheadings --show=NAME 2>/dev/null | sed 's/^/swap /'
    for k in incus caddy irqbalance netfilter-persistent; do
      v=$(systemctl is-active "$k" 2>/dev/null)
      echo "service $k ${v:-unknown}"
    done
    command -v nft >/dev/null 2>&1 && nft list table inet incus 2>/dev/null | sed 's/^/nft-incus /'
    sh -c "$(rc_probe)"
  } | sed 's/^/host| /'
}
