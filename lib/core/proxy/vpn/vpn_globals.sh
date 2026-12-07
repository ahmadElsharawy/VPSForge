#!/bin/bash
# VPN (Xray VLESS + Reality, Xray VLESS + TLS, Hysteria2, WireGuard, AmneziaWG) settings shared by the VPN functions.
# Xray encrypts with AES-GCM, which modern CPUs (x86 AES-NI, ARM crypto extensions) do in hardware:
# measured 3.5x faster than WireGuard on a 1-CPU ARM server.
VPN_XRAY_VERSION="v26.11.9"           # tested release from github.com/XTLS/Xray-core
VPN_HY_VERSION="v2.13.0"              # tested release from github.com/apernet/hysteria (checked against its hashes.txt)
VPN_AWG_GO_VERSION="v3.1.20261116"    # github.com/amnezia-vpn/amneziawg-go tag (built by .github/workflows/awg-build.yml)
VPN_AWG_TOOLS_VERSION="v3.1.20260812" # github.com/amnezia-vpn/amneziawg-tools tag (same workflow)
VPN_AWG_RELEASE_URL="https://github.com/ahmadElsharawy/VPSForge/releases/download/awg-${VPN_AWG_GO_VERSION}-${VPN_AWG_TOOLS_VERSION}"
# sha256 of each static file in that release (its SHA256SUMS); a rebuild must update these
VPN_AWG_SHA256="amneziawg-go-linux-amd64=cd1be2ceca9aab244a6cffa77bb9fa01875e5cdff4f7811605636873e113e6a8
amneziawg-go-linux-arm64=9751c89b276b22d4568fe2893684790ca08bec5a09f6b10a55dbb1d59de6ddb3
awg-linux-amd64=93f4fca975d6093caa3551889b9cf3a53589c41b97533d1823201182b2d7ee18
awg-linux-arm64=a8c592aad0606259319dfcd78fe3f46782673c3cc2396846d3aaf1931d711170"
VPN_INNER_PORT=8443                   # port Xray listens on inside the VPS (TCP)
VPN_GUEST_DIR="/etc/vpsforge-vpn"     # config, keys, device list inside the VPS
VPN_SUB_DIR="/opt/vpsforge/vpn-sub"   # on the server, one folder per VPN (by its public port): subscription tokens, files, QR pages
VPN_SUB_UPDATE_HOURS=6                # VPN apps refresh a subscription this often (they can also update by hand)
VPN_SNI="www.speedtest.net"           # Reality: the VPN looks like a visit to this HTTPS site (TLS 1.3 + HTTP/2)
VPN_API_PORT=10085                    # Xray statistics API, only on 127.0.0.1 inside the VPS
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
