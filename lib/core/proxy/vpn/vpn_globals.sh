#!/bin/bash
# VPN (Xray VLESS + Reality, Xray VLESS + TLS, Hysteria2, WireGuard, AmneziaWG) settings shared by the VPN functions.
# Xray encrypts with AES-GCM, which modern CPUs (x86 AES-NI, ARM crypto extensions) do in hardware:
# measured 3.5x faster than WireGuard on a 1-CPU ARM server.
VPN_XRAY_VERSION="v26.11.9"           # tested release from github.com/XTLS/Xray-core
VPN_HY_VERSION="v2.13.0"              # tested release from github.com/apernet/hysteria (checked against its hashes.txt)
VPN_AWG_GO_VERSION="v3.1.20261116"    # latest tag from github.com/amnezia-vpn/amneziawg-go (source-only; no prebuilt GitHub release assets)
VPN_AWG_TOOLS_VERSION="v3.1.20260812" # latest release from github.com/amnezia-vpn/amneziawg-tools (amd64 prebuilt zip; arm64 built from source)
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
VPN_AWG_PORTS="443 2053 4443 8443 51821 2083 2087"
