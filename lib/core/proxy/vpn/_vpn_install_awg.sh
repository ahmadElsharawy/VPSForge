#!/bin/bash
# Install userspace amneziawg-go and amneziawg-tools (awg) inside a VPS container.
#   _vpn_install_awg <vps>
_vpn_install_awg() {
  local vps="${1:?vps}"
  incus exec "$vps" --env GOVER="$VPN_AWG_GO_VERSION" --env TOOLSVER="$VPN_AWG_TOOLS_VERSION" -- sh -c '
    set -e
    if ! command -v curl >/dev/null 2>&1 || ! command -v unzip >/dev/null 2>&1 || ! command -v tar >/dev/null 2>&1; then
      if command -v apt-get >/dev/null 2>&1; then
        export DEBIAN_FRONTEND=noninteractive
        apt-get -o Acquire::ForceIPv4=true update
        apt-get -o Acquire::ForceIPv4=true install -y --no-install-recommends curl unzip tar ca-certificates
      elif command -v apk >/dev/null 2>&1; then
        apk add --no-cache curl unzip tar ca-certificates
      elif command -v dnf >/dev/null 2>&1; then
        dnf install -y curl unzip tar ca-certificates
      else
        echo "Unsupported package manager."; exit 1
      fi
    fi

    # 1) amneziawg-tools (awg):
    # Prebuilt release zips exist for amd64 (ubuntu-22.04 and alpine-3.19) with awg.sha256 inside;
    # arm64 (or distros incompatible with the prebuilt binary) builds from the tagged source tarball
    # (GitHub source tarballs do not publish sha256 files; requires gcc + make).
    if ! /usr/local/bin/awg --version 2>/dev/null | grep -qF "${TOOLSVER#v}"; then
      arch=$(uname -m)
      t=$(mktemp -d)
      ok=0
      if [ "$arch" = "x86_64" ] || [ "$arch" = "amd64" ]; then
        pkg="ubuntu-22.04-amneziawg-tools"
        [ -f /etc/alpine-release ] && pkg="alpine-3.19-amneziawg-tools"
        u="https://github.com/amnezia-vpn/amneziawg-tools/releases/download/$TOOLSVER/$pkg.zip"
        if curl -4 -fsSL -o "$t/t.zip" "$u" && unzip -o -q "$t/t.zip" -d "$t"; then
          want=$(tr -d " \r\n" < "$t/$pkg/awg.sha256" 2>/dev/null || true)
          have=$(sha256sum "$t/$pkg/awg" | cut -d" " -f1)
          if [ -n "$want" ] && [ "$want" = "$have" ] && "$t/$pkg/awg" --version >/dev/null 2>&1; then
            install -m 755 "$t/$pkg/awg" /usr/local/bin/awg
            ok=1
          fi
        fi
      fi
      if [ "$ok" != 1 ]; then
        if ! command -v make >/dev/null 2>&1 || ! command -v cc >/dev/null 2>&1; then
          if command -v apt-get >/dev/null 2>&1; then
            export DEBIAN_FRONTEND=noninteractive
            apt-get -o Acquire::ForceIPv4=true update
            apt-get -o Acquire::ForceIPv4=true install -y --no-install-recommends build-essential
          elif command -v apk >/dev/null 2>&1; then
            apk add --no-cache build-base linux-headers
          elif command -v dnf >/dev/null 2>&1; then
            dnf install -y gcc make
          fi
        fi
        u="https://github.com/amnezia-vpn/amneziawg-tools/archive/refs/tags/$TOOLSVER.tar.gz"
        curl -4 -fsSL -o "$t/tools.tar.gz" "$u"
        tar -xzf "$t/tools.tar.gz" -C "$t"
        make -C "$t"/amneziawg-tools-*/src wg
        install -m 755 "$t"/amneziawg-tools-*/src/wg /usr/local/bin/awg
      fi
      rm -rf "$t"
    fi

    # 2) amneziawg-go (userspace daemon):
    # Upstream github.com/amnezia-vpn/amneziawg-go publishes git tags and Docker images only
    # (no prebuilt GitHub Release binaries and no tarball sha256), so it is compiled from source.
    # Requires Go >= 1.25 (or Go >= 1.21 with GOTOOLCHAIN=auto); on glibc Linux the official Go
    # tarball is fetched into the temp build dir, sha256-verified, and removed after building.
    if ! /usr/local/bin/amneziawg-go --version 2>/dev/null | grep -qF "$GOVER"; then
      t=$(mktemp -d)
      gobin=$(command -v go 2>/dev/null || true)
      need_go=1
      if [ -n "$gobin" ]; then
        gv=$("$gobin" version 2>/dev/null | awk "{ print \$3 }")
        case "$gv" in go1.2[1-9]*|go1.[3-9][0-9]*|go[2-9].*) need_go=0;; esac
      fi
      if [ "$need_go" = 1 ]; then
        if [ -f /etc/alpine-release ] && command -v apk >/dev/null 2>&1; then
          apk add --no-cache go
          gobin=$(command -v go)
        else
          case "$(uname -m)" in
            x86_64|amd64) ga=amd64 ;;
            aarch64|arm64) ga=arm64 ;;
            *) echo "Unsupported CPU: $(uname -m)"; rm -rf "$t"; exit 1 ;;
          esac
          gover=$(curl -4 -fsSL "https://go.dev/VERSION?m=text" | awk "NR == 1 { print; exit }" | tr -d "\r\n")
          gu="https://dl.google.com/go/${gover}.linux-${ga}.tar.gz"
          curl -4 -fsSL -o "$t/go.tgz" "$gu"
          want=$(curl -4 -fsSL "${gu}.sha256" | tr -d " \r\n")
          have=$(sha256sum "$t/go.tgz" | cut -d" " -f1)
          [ -n "$want" ] && [ "$want" = "$have" ] || { echo "Go download checksum mismatch."; rm -rf "$t"; exit 1; }
          tar -xzf "$t/go.tgz" -C "$t"
          gobin="$t/go/bin/go"
        fi
      fi
      curl -4 -fsSL -o "$t/awg-go.tar.gz" "https://github.com/amnezia-vpn/amneziawg-go/archive/refs/tags/$GOVER.tar.gz"
      tar -xzf "$t/awg-go.tar.gz" -C "$t"
      cd "$t"/amneziawg-go-*
      printf "package main\n\nconst Version = \"%s\"\n" "$GOVER" > version.go
      GOGC=50 GOMAXPROCS=1 GOTOOLCHAIN=auto GOCACHE="$t/gocache" GOPATH="$t/gopath" \
        "$gobin" build -trimpath -ldflags "-s -w" -o "$t/amneziawg-go"
      "$t/amneziawg-go" --version | grep -qF "$GOVER"
      install -m 755 "$t/amneziawg-go" /usr/local/bin/amneziawg-go
      cd /
      rm -rf "$t"
    fi
    /usr/local/bin/awg --version >/dev/null && /usr/local/bin/amneziawg-go --version >/dev/null
  ' </dev/null
}
