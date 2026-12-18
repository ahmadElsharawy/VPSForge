#!/bin/bash
# Build and load the AmneziaWG kernel module on the host with DKMS, so each VPN VPS runs awg0 in the
# kernel (like wg0) instead of the userspace amneziawg-go, which used the VPS's single vCPU for every
# packet. DKMS rebuilds it after a kernel update (the kernel flavour's headers meta package is installed).
# Packages go through vpsforge_apt_install, so "vpsforge uninstall" removes them. Any failure only warns:
# the VPN keeps amneziawg-go.
_ensure_host_awg_kmod() {
  local v="$VPN_AWG_KMOD_VERSION" c="$VPN_AWG_KMOD_COMMIT" t src meta
  if ! modinfo amneziawg >/dev/null 2>&1; then
    command -v apt-get >/dev/null 2>&1 || return 0
    # headers for the running kernel, and the flavour's meta package (linux-image-oracle -> linux-headers-oracle)
    meta=$(dpkg-query -W -f='${db:Status-Abbrev} ${binary:Package}\n' 'linux-image-*' 2>/dev/null \
      | awk '$1 == "ii" && $2 !~ /[0-9]\.[0-9]/ { sub(/^linux-image-/, "linux-headers-", $2); print $2; exit }')
    vpsforge_apt_install "linux-headers-$(uname -r)" dkms build-essential >/dev/null 2>&1 \
      || { echo "  AmneziaWG kernel module: kernel headers or build tools are not available (the VPN keeps amneziawg-go)."; return 0; }
    [ -n "$meta" ] && vpsforge_apt_install "$meta" >/dev/null 2>&1
    t=$(mktemp -d)
    if ! curl -4 -fsSL --retry 3 -o "$t/src.tgz" "https://github.com/amnezia-vpn/amneziawg-linux-kernel-module/archive/$c.tar.gz" \
      || [ "$(sha256sum "$t/src.tgz" | cut -d' ' -f1)" != "$VPN_AWG_KMOD_SHA256" ]; then
      echo "  AmneziaWG kernel module: source download failed or is damaged (the VPN keeps amneziawg-go)."
      rm -rf "$t"; return 0
    fi
    tar -xzf "$t/src.tgz" -C "$t"
    src="$t/amneziawg-linux-kernel-module-$c/src"
    dkms remove -m amneziawg -v "$v" --all >/dev/null 2>&1 || true
    rm -rf "/usr/src/amneziawg-$v"
    if ! make -C "$src" dkms-install >/dev/null 2>&1 \
      || ! dkms add -m amneziawg -v "$v" >/dev/null 2>&1 \
      || ! dkms install -m amneziawg -v "$v" >/dev/null 2>&1; then
      echo "  AmneziaWG kernel module: the build failed on kernel $(uname -r) (the VPN keeps amneziawg-go)."
      dkms remove -m amneziawg -v "$v" --all >/dev/null 2>&1 || true
      rm -rf "$t" "/usr/src/amneziawg-$v"; return 0
    fi
    rm -rf "$t"
  fi
  modprobe amneziawg >/dev/null 2>&1 || { echo "  AmneziaWG kernel module: it does not load (the VPN keeps amneziawg-go)."; return 0; }
  echo amneziawg > /etc/modules-load.d/vpsforge-awg.conf
}
