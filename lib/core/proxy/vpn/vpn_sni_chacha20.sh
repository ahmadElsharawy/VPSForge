#!/bin/bash
# Check whether <site>:443 negotiates TLS_CHACHA20_POLY1305_SHA256 when a TLS 1.3 client offers it first
# (ahead of AES-GCM). Prints the negotiated cipher on stdout when known.
# Returns: 0 = ChaCha20 negotiated, 1 = another TLS 1.3 cipher negotiated, 2 = could not determine.
#   vpn_sni_chacha20 <site>
vpn_sni_chacha20() {
  local site="${1:?site}" suites out cipher
  is_valid_vpn_sni "$site" || return 2
  suites="TLS_CHACHA20_POLY1305_SHA256:TLS_AES_128_GCM_SHA256:TLS_AES_256_GCM_SHA384"
  out=""
  cipher=""
  if command -v openssl >/dev/null 2>&1; then
    if command -v timeout >/dev/null 2>&1; then
      out=$(timeout 10 openssl s_client -connect "$site:443" -servername "$site" -tls1_3 -alpn h2 -ciphersuites "$suites" -brief </dev/null 2>&1 || true)
    else
      out=$(openssl s_client -connect "$site:443" -servername "$site" -tls1_3 -alpn h2 -ciphersuites "$suites" -brief </dev/null 2>&1 || true)
    fi
    cipher=$(printf '%s\n' "$out" | awk '
      /Ciphersuite:[ \t]*TLS_[A-Za-z0-9_]+/ { sub(/.*Ciphersuite:[ \t]*/, ""); sub(/[ \t\r\n].*/, ""); print; exit }
      /Cipher[ \t]*:[ \t]*TLS_[A-Za-z0-9_]+/ { sub(/.*Cipher[ \t]*:[ \t]*/, ""); sub(/[ \t\r\n].*/, ""); print; exit }
      /Cipher is[ \t]+TLS_[A-Za-z0-9_]+/ { sub(/.*Cipher is[ \t]+/, ""); sub(/[ \t\r\n].*/, ""); print; exit }
    ')
  elif command -v curl >/dev/null 2>&1; then
    out=$(curl -v -s -o /dev/null -m 10 --tlsv1.3 --http2 --tls13-ciphers "$suites" "https://$site/" 2>&1 || true)
    cipher=$(printf '%s\n' "$out" | awk '
      /SSL connection using TLSv1\.3 \/ TLS_[A-Za-z0-9_]+/ { sub(/.*SSL connection using TLSv1\.3 \/ /, ""); sub(/[ \t\/\r\n].*/, ""); print; exit }
    ')
  else
    return 2
  fi
  [ -n "$cipher" ] || return 2
  printf '%s\n' "$cipher"
  [ "$cipher" = "TLS_CHACHA20_POLY1305_SHA256" ]
}
