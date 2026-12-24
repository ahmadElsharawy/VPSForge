#!/bin/bash
# Offline tests: an update brings new program versions to a VPN made before it, only when they differ, checked first,
# and goes back to the old program when the new one does not run. The "VPS" is a folder; nothing is downloaded.
programs_case() {
  local d out
  d=$(mktemp -d)
  mkdir -p "$d/v/bin" "$d/v/etc" "$d/tools"
  printf '#!/bin/sh\nexit 0\n' > "$d/tools/sleep"
  # a program "runs" when run.<name> exists and the file in place is not marked dead
  cat > "$d/tools/pgrep" <<'EOT'
#!/bin/sh
[ -f "$PG_DIR/run.$2" ] && ! grep -q "# dead" "$PG_DIR/bin/$2" && echo 77
EOT
  printf '#!/bin/sh\necho "$PG_DIR/bin/$P"\n' > "$d/tools/readlink"
  chmod +x "$d/tools/"*
  out=$(
    VPN_GUEST_DIR="$d/v/etc"
    # prog NAME VERSION [mark]: a stand-in program; "# picky" refuses the settings, "# dead" does not stay up
    prog() {
      local line="Xray $2 (test)"
      case "$1" in hysteria) line="Version:	v$2" ;; sing-box) line="sing-box version $2" ;; esac
      printf '#!/bin/sh\n# %s\ncase "$1" in version) echo "%s" ;; *) ! grep -q "^# picky" "$0" ;; esac\n' "${3:-ok}" "$line"
    }
    incus() {
      local kv=() a=(); shift 2
      while [ "$1" != "--" ]; do case "$1" in --env) kv+=("${2//\/usr\/local\/bin/$d/v/bin}"); shift ;; esac; shift; done; shift
      for x in "$@"; do a+=("${x//\/usr\/local\/bin/$d/v/bin}"); done
      env "${kv[@]}" PG_DIR="$d/v" PATH="$d/tools:$PATH" "${a[@]}"
    }
    put() { echo "get $1" >> "$d/log"; [ -z "$NONET" ] || return 1; mkdir -p "$d/v/bin/.vpsforge-new"; prog "$1" "$2" "$MARK" > "$d/v/bin/.vpsforge-new/$1"; chmod +x "$d/v/bin/.vpsforge-new/$1"; }
    _vpn_install_xray() { put xray "${VPN_XRAY_VERSION#v}"; }
    _vpn_install_hy() { put hysteria "${VPN_HY_VERSION#v}"; }
    _vpn_install_sb() { put sing-box "${VPN_SB_VERSION#v}"; }
    reset() {
      local p; : > "$d/log"; MARK="" NONET=""; echo sig > "$d/v/etc/applied.sig"; echo '{}' > "$d/v/etc/config.json"; echo '{}' > "$d/v/etc/sb.json"
      prog xray "${1:-${VPN_XRAY_VERSION#v}}" > "$d/v/bin/xray"; prog hysteria "${VPN_HY_VERSION#v}" > "$d/v/bin/hysteria"; prog sing-box "${VPN_SB_VERSION#v}" > "$d/v/bin/sing-box"
      for p in xray hysteria sing-box; do chmod +x "$d/v/bin/$p"; : > "$d/v/run.$p"; done
    }
    ver() { "$d/v/bin/xray" version | cut -d' ' -f2; }
    rest() { ls -A "$d/v/bin" | grep -c vpsforge; }
    reset; _vpn_programs_update v >/dev/null; echo "same:[$VPN_PROGS] $(wc -l < "$d/log" | tr -d ' ') $(cat "$d/v/etc/applied.sig")"
    reset 1.0.0; _vpn_programs_update v >/dev/null; echo "new:[$VPN_PROGS] $(cat "$d/log") $([ "v$(ver)" = "$VPN_XRAY_VERSION" ] && echo in) $([ -e "$d/v/etc/applied.sig" ] || echo due)"
    _vpn_programs_settle v "$VPN_PROGS" >/dev/null; echo "kept:$? $([ "v$(ver)" = "$VPN_XRAY_VERSION" ] && echo in) $(rest)"
    reset 1.0.0; MARK=picky; _vpn_programs_update v >/dev/null; echo "picky:[$VPN_PROGS] $(ver) $(rest) $(cat "$d/v/etc/applied.sig")"
    reset 1.0.0; NONET=1; _vpn_programs_update v >/dev/null; echo "nonet:[$VPN_PROGS] $(ver) $(rest)"
    reset 1.0.0; MARK=dead; _vpn_programs_update v >/dev/null; _vpn_programs_settle v "$VPN_PROGS" >/dev/null; echo "dead:$? $(ver) $(rest)"
    reset 1.0.0; _vpn_programs_update v >/dev/null; _vpn_programs_settle v "$VPN_PROGS" no >/dev/null; echo "noapply:$? $(ver)"
    reset 1.0.0; rm -f "$d/v/run.xray"; _vpn_programs_update v >/dev/null; _vpn_programs_settle v "$VPN_PROGS" >/dev/null; echo "off:$? $VPN_PROGS"
    reset; rm -f "$d/v/bin/sing-box"; _vpn_programs_update v >/dev/null; echo "missing:[$VPN_PROGS] $(wc -l < "$d/log" | tr -d ' ')"
  )
  t "programs: the right versions are left alone, nothing is downloaded" "same:[] 0 sig" "$(grep '^same:' <<< "$out")"
  t "programs: only the one that differs is replaced, and the settings are due" "new:[ xray:1] get xray in due" "$(grep '^new:' <<< "$out")"
  t "programs: it runs: kept, no old copy left" "kept:0 in 0" "$(grep '^kept:' <<< "$out")"
  t "programs: a new one that refuses the settings never takes the place" "picky:[] 1.0.0 0 sig" "$(grep '^picky:' <<< "$out")"
  t "programs: no download: the old one stays" "nonet:[] 1.0.0 0" "$(grep '^nonet:' <<< "$out")"
  t "programs: a new one that does not stay up goes back to the old one" "dead:1 1.0.0 0" "$(grep '^dead:' <<< "$out")"
  t "programs: the settings could not be applied: back to the old one" "noapply:1 1.0.0" "$(grep '^noapply:' <<< "$out")"
  t "programs: one that was not running is not expected to run" "off:0  xray:0" "$(grep '^off:' <<< "$out")"
  t "programs: a missing program is not added by an update" "missing:[] 0" "$(grep '^missing:' <<< "$out")"
  rm -rf "$d"
}
