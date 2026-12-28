#!/bin/bash
# VPN (Xray VLESS + Reality, Xray VLESS + TLS, Hysteria2, WireGuard, AmneziaWG, sing-box Reality) settings shared by the VPN functions.
# Xray encrypts with AES-GCM, which modern CPUs (x86 AES-NI, ARM crypto extensions) do in hardware:
# measured 3.5x faster than WireGuard on a 1-CPU ARM server.
VPN_XRAY_VERSION="v26.12.22"          # tested release from github.com/XTLS/Xray-core
VPN_HY_VERSION="v2.13.0"              # tested release from github.com/apernet/hysteria
# sha256 of the Xray zips and the Hysteria2 files of those releases (as published with them, 2026-12-28): a download is
# compared with these, not with a list from the same page. A new version must update them.
# v26.12.22, not older: v26.11.9 often never told a REALITY client to stop decrypting twice (records split over reads), and a
# weak router then got about a third of its speed on that connection.
VPN_XRAY_SHA256="64=70d9c5eaee8950b117c1a00ee118ae1e65d3bfd4217c7447a4b37b0cb9d7d34e
arm64-v8a=8285bb6947cd549abdee391ec022860bdf1230a410b4fc57bd2ecbedbe9c4bd6"
VPN_HY_SHA256="amd64=907ba8c9693edb104b20582681fb7dc15639d5b64a9cbb616a7b539190a86691
arm64=a68a61a84452ca250ce0368202521965ca9cc9d801a404f1dc9008ac6cf677a7"
VPN_AWG_GO_VERSION="v3.1.20261116"    # github.com/amnezia-vpn/amneziawg-go tag (built by .github/workflows/awg-build.yml)
VPN_AWG_TOOLS_VERSION="v3.1.20260812" # github.com/amnezia-vpn/amneziawg-tools tag (same workflow)
VPN_AWG_RELEASE_URL="https://github.com/ahmadElsharawy/VPSForge/releases/download/awg-${VPN_AWG_GO_VERSION}-${VPN_AWG_TOOLS_VERSION}"
# sha256 of each static file in that release (its SHA256SUMS); a rebuild must update these
VPN_AWG_SHA256="amneziawg-go-linux-amd64=cd1be2ceca9aab244a6cffa77bb9fa01875e5cdff4f7811605636873e113e6a8
amneziawg-go-linux-arm64=9751c89b276b22d4568fe2893684790ca08bec5a09f6b10a55dbb1d59de6ddb3
awg-linux-amd64=93f4fca975d6093caa3551889b9cf3a53589c41b97533d1823201182b2d7ee18
awg-linux-arm64=a8c592aad0606259319dfcd78fe3f46782673c3cc2396846d3aaf1931d711170"
# AmneziaWG kernel module for the HOST (DKMS), so awg0 runs in the kernel like wg0. Source pinned by commit
# and the sha256 of GitHub's archive of it; built and checked on kernel 7.0 (Oracle, 2026-12-18).
VPN_AWG_KMOD_COMMIT="63ed35de3d3f135b17e8eae0b84949e7700303be"
VPN_AWG_KMOD_SHA256="e5c598f9dcfc8815a2fcce2a3557ae46456df2bcfd894287e0871f1220fbbd89"
VPN_AWG_KMOD_VERSION="1.0.0"          # PACKAGE_VERSION in its src/dkms.conf: the /usr/src/amneziawg-<v> folder
VPN_INNER_PORT=8443                   # port Xray listens on inside the VPS (TCP)
VPN_GUEST_DIR="/etc/vpsforge-vpn"     # config, keys, device list inside the VPS
VPN_SUB_DIR="/opt/vpsforge/vpn-sub"   # on the server, one folder per VPN (by its public port): subscription tokens, files, QR pages
VPN_SUB_UPDATE_HOURS=6                # VPN apps refresh a subscription this often (they can also update by hand)
VPN_SNI="www.speedtest.net"           # Reality: the VPN looks like a visit to this HTTPS site (TLS 1.3 + HTTP/2)
VPN_API_PORT=10085                    # Xray statistics API, only on 127.0.0.1 inside the VPS
VPN_HY_API_PORT=10086                 # Hysteria2 Traffic Stats API, only on 127.0.0.1 inside the VPS
VPN_TLS_INNER_PORT=18443              # port Xray's VLESS+TLS inbound listens on inside the VPS (TCP)
VPN_HY_INNER_PORT=18444               # port Hysteria2 listens on inside the VPS (UDP)
VPN_TLS_PORT_OFFSET=10000             # public VLESS+TLS port = public VPN port + this (TCP)
VPN_TLS_SNI="www.speedtest.net"                 # VLESS+TLS: name in the self-signed certificate and in the link
VPN_HY_SNI="www.speedtest.net"            # Hysteria2: name in the self-signed certificate and in the link
VPN_HY_MASQUERADE_URL="https://www.bing.com/"   # Hysteria2: what a browser sees when it visits the port
# Hysteria2 public UDP ports, tried in this order for each new VPN (first one free on this server).
# All 17 tested from a mobile network that blocks other UDP ports (8443, 3478 and high ports were blocked there).
VPN_HY_PORTS="443 2053 2083 2087 2096 4443 80 2052 2082 2086 2095 8080 8880 500 4500 1194 5060"
VPN_WG_INNER_PORT=51820               # WireGuard listens on this UDP port inside the VPS
# WireGuard public UDP ports, tried in order for each VPN (first one free on this server).
# The tunnel network 10.66.66.0/24 is fixed in the VPS script: server 10.66.66.1, devices 10.66.66.2 and up.
VPN_WG_PORTS="51820 4500 1194 500 5060 2408 1701"
VPN_AWG_INNER_PORT=51821              # AmneziaWG listens on this UDP port inside the VPS
# AmneziaWG public UDP ports, tried in order for each VPN (first one free on this server).
# The tunnel network 10.77.77.0/24 is fixed in the VPS script: server 10.77.77.1, devices 10.77.77.2 and up.
# AmneziaWG 2.0 first packet that looks like QUIC (client side only). Measured on an MT7621 router:
# 151.7/153 Mbps with it, about the same as without (2026-12-07). Old AWG 1.x apps may refuse
# the config, so the AmneziaVPN/AmneziaWG apps must be 2.0+ (OpenWrt kmod-amneziawg 1.20261113+ is).
VPN_AWG_I1="<b 0xc00000000108><r 32>"
VPN_AWG_PORTS="443 2053 4443 8443 51821 2083 2087"
# sing-box: a second VLESS+Reality server (same UUIDs, keys, short id and SNI as Xray's Reality) for weak routers.
# Xray's Reality server always answers with AES-GCM; sing-box takes the cipher from the client's order, so a router whose
# client offers ChaCha20 first (DevGuard's sing-box does, with fp=chrome) gets ChaCha20 on a CPU without AES
# (MT7621: AES-GCM in Go carries about a third as much). Routers need sing-box >= 1.14.8.
VPN_SB_VERSION="v1.14.8"              # github.com/SagerNet/sing-box release (sha256 below = the release's own digests)
VPN_SB_SHA256="amd64=6e8f1df4be5a483351e55a2e6ab24e21b7a2c804d2d787a7899c7a969ee9f9b7
arm64=26f6c5b2d0b5aa6d7397e55dfe594bdcd4cdb2a40e196bbe01c2acacd111fd70"
VPN_SB_INNER_PORT=18445               # port sing-box listens on inside the VPS (TCP)
VPN_SB_PORT_OFFSET=10000              # public sing-box port = public VPN port - this when that is >= 1024 (TLS uses + this)
# Fallback public TCP ports for sing-box when "VPN port - 10000" is taken or too low (first one free on this server).
VPN_SB_PORTS="8443 2096 2087 2083 2053 4443 8880 8080 9443"
VPN_SBTLS_INNER_PORT=18446            # port sing-box's VLESS+TLS+Vision inbound (for routers) listens on inside the VPS (TCP)
VPN_SBTLS_PORT_OFFSET=20000           # public VLESS+TLS+Vision port = public VPN port - this when that is >= 1024
VPN_SBTLS_PORTS="2053 2083 2087 2096 9443 4443 8880 8080 8443"
VPN_SB_MARK_BASE=7700000              # sing-box usage: each device's outgoing sockets get mark BASE+n (counted by iptables, see sb_collect)

# vpn_guest_uid VPS: the host uid that is root inside the VPS (an unprivileged VPS maps it to a high id).
vpn_guest_uid() {
  local pid u
  pid=$(incus info "$1" 2>/dev/null | awk '/^PID:/ { print $2; exit }')
  u=$(awk '$1 == 0 { print $2; exit }' "/proc/${pid:-0}/uid_map" 2>/dev/null)
  echo "${u:-0}"
}
