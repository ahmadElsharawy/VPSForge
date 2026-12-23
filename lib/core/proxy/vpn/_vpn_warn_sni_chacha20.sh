#!/bin/bash
# Warn when a chosen Reality SNI does not negotiate ChaCha20 for a client that offers it first.
# Non-fatal: always returns 0 so the user can still keep the chosen SNI.
#   _vpn_warn_sni_chacha20 <site>
_vpn_warn_sni_chacha20() {
  local site="${1:?site}" cipher rc
  cipher=$(vpn_sni_chacha20 "$site")
  rc=$?
  case "$rc" in
    0) return 0 ;;
    1)
      echo "WARNING: $site negotiated ${cipher:-another cipher} instead of ChaCha20 when offered first; routers without hardware AES may be slower or mismatch this SNI."
      ;;
    *)
      echo "WARNING: could not verify whether $site negotiates ChaCha20 when offered first."
      ;;
  esac
  return 0
}
