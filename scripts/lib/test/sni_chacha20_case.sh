#!/bin/bash
# Offline tests for Reality SNI ChaCha20 negotiation checks (vpn_sni_chacha20, _vpn_warn_sni_chacha20,
# and their integration into vpn_set_sni and vpn_wizard_step_sni).
sni_chacha20_case() {
  local d out rc awk_bin
  d=$(mktemp -d)
  mkdir -p "$d/bin" "$d/curlonly"

  cat > "$d/bin/timeout" <<'EOF_TO'
#!/bin/sh
shift
exec "$@"
EOF_TO
  cat > "$d/bin/openssl" <<'EOF_OS'
#!/bin/sh
printf '%s\n' "$*" > "$SNI_TEST_DIR/openssl.args"
m=""
[ -r "$SNI_TEST_DIR/mode" ] && read -r m < "$SNI_TEST_DIR/mode"
case "$m" in
  chacha)
    printf 'CONNECTION ESTABLISHED\nProtocol version: TLSv1.3\nCiphersuite: TLS_CHACHA20_POLY1305_SHA256\n'
    exit 0
    ;;
  aes)
    printf 'CONNECTION ESTABLISHED\nProtocol version: TLSv1.3\nCiphersuite: TLS_AES_128_GCM_SHA256\n'
    exit 0
    ;;
  fail)
    printf 'connect:errno=111\n' >&2
    exit 1
    ;;
esac
exit 1
EOF_OS
  cat > "$d/bin/curl" <<'EOF_CU'
#!/bin/sh
printf '%s\n' "$*" > "$SNI_TEST_DIR/curl.args"
m=""
[ -r "$SNI_TEST_DIR/mode" ] && read -r m < "$SNI_TEST_DIR/mode"
case "$m" in
  chacha)
    printf '* SSL connection using TLSv1.3 / TLS_CHACHA20_POLY1305_SHA256\n' >&2
    exit 0
    ;;
  aes)
    printf '* SSL connection using TLSv1.3 / TLS_AES_128_GCM_SHA256 / x25519 / id-ecPublicKey\n' >&2
    exit 0
    ;;
  fail)
    exit 7
    ;;
esac
exit 1
EOF_CU
  awk_bin=$(command -v awk)
  printf '#!/bin/sh\nexec "%s" "$@"\n' "$awk_bin" > "$d/curlonly/awk"
  cp "$d/bin/curl" "$d/curlonly/curl"
  chmod +x "$d/bin/"* "$d/curlonly/"*

  # 1) openssl negotiates ChaCha20 -> rc 0, offers ChaCha20 first ahead of AES-GCM, no warning
  echo chacha > "$d/mode"
  out=$(PATH="$d/bin:$PATH" SNI_TEST_DIR="$d" vpn_sni_chacha20 good.example.com); rc=$?
  t "sni chacha20: openssl ChaCha20 returns 0 and cipher" "0 TLS_CHACHA20_POLY1305_SHA256" "$rc $out"
  t "sni chacha20: offers ChaCha20 first ahead of AES-GCM" "1" \
    "$(grep -c -- '-tls1_3 .*-ciphersuites TLS_CHACHA20_POLY1305_SHA256:TLS_AES_128_GCM_SHA256:TLS_AES_256_GCM_SHA384' "$d/openssl.args")"
  out=$(PATH="$d/bin:$PATH" SNI_TEST_DIR="$d" _vpn_warn_sni_chacha20 good.example.com); rc=$?
  t "sni chacha20: no warning when ChaCha20 negotiated" "0 " "$rc $out"

  # 2) openssl negotiates AES-GCM -> rc 1, non-fatal warning naming the cipher
  echo aes > "$d/mode"
  out=$(PATH="$d/bin:$PATH" SNI_TEST_DIR="$d" vpn_sni_chacha20 aes.example.com); rc=$?
  t "sni chacha20: openssl AES-GCM returns 1 and cipher" "1 TLS_AES_128_GCM_SHA256" "$rc $out"
  out=$(PATH="$d/bin:$PATH" SNI_TEST_DIR="$d" _vpn_warn_sni_chacha20 aes.example.com); rc=$?
  t "sni chacha20: warns without failing when AES-GCM negotiated" "0 1" \
    "$rc $(printf '%s\n' "$out" | grep -c 'WARNING:.*TLS_AES_128_GCM_SHA256.*ChaCha20')"

  # 3) openssl connection error -> rc 2, non-fatal warning
  echo fail > "$d/mode"
  out=$(PATH="$d/bin:$PATH" SNI_TEST_DIR="$d" vpn_sni_chacha20 err.example.com); rc=$?
  t "sni chacha20: connection failure returns 2" "2 " "$rc $out"
  out=$(PATH="$d/bin:$PATH" SNI_TEST_DIR="$d" _vpn_warn_sni_chacha20 err.example.com); rc=$?
  t "sni chacha20: warns when check cannot verify" "0 1" \
    "$rc $(printf '%s\n' "$out" | grep -c 'WARNING: could not verify.*ChaCha20')"

  # 4) curl fallback when openssl is unavailable (including curl 8.5 trailing fields)
  echo chacha > "$d/mode"
  out=$(PATH="$d/curlonly" SNI_TEST_DIR="$d" vpn_sni_chacha20 good.example.com); rc=$?
  t "sni chacha20: curl fallback ChaCha20 returns 0" "0 TLS_CHACHA20_POLY1305_SHA256" "$rc $out"
  t "sni chacha20: curl offers ChaCha20 first ahead of AES-GCM" "1" \
    "$(grep -c -- '--tls13-ciphers TLS_CHACHA20_POLY1305_SHA256:TLS_AES_128_GCM_SHA256:TLS_AES_256_GCM_SHA384' "$d/curl.args")"
  echo aes > "$d/mode"
  out=$(PATH="$d/curlonly" SNI_TEST_DIR="$d" vpn_sni_chacha20 aes.example.com); rc=$?
  t "sni chacha20: curl fallback AES-GCM returns 1 and clean cipher" "1 TLS_AES_128_GCM_SHA256" "$rc $out"

  # 5) invalid SNI rejected before invoking openssl
  vpn_sni_chacha20 "bad host" >/dev/null; rc=$?
  t "sni chacha20: invalid hostname returns 2" "2" "$rc"

  # 6) vpn_set_sni warns on AES-GCM SNI and still completes, quiet on ChaCha20 SNI
  out=$(
    export PATH="$d/bin:$PATH" SNI_TEST_DIR="$d"
    vpn_get_port() { echo 8443; }
    is_vps_running() { return 0; }
    vpn_sni_supported() { return 0; }
    incus() { return 0; }
    vpn_server_setup() { echo "setup:$1"; }
    echo aes > "$d/mode"
    vpn_set_sni v1 reality aes.example.com
  ); rc=$?
  t "sni chacha20: vpn_set_sni warns on AES-GCM and still applies" "0 1 1" \
    "$rc $(printf '%s\n' "$out" | grep -c 'WARNING:.*ChaCha20') $(printf '%s\n' "$out" | grep -c '^setup:v1$')"
  out=$(
    export PATH="$d/bin:$PATH" SNI_TEST_DIR="$d"
    vpn_get_port() { echo 8443; }
    is_vps_running() { return 0; }
    vpn_sni_supported() { return 0; }
    incus() { return 0; }
    vpn_server_setup() { echo "setup:$1"; }
    echo chacha > "$d/mode"
    vpn_set_sni v1 reality good.example.com
  ); rc=$?
  t "sni chacha20: vpn_set_sni has no warning on ChaCha20" "0 0 1" \
    "$rc $(printf '%s\n' "$out" | grep -c 'WARNING:') $(printf '%s\n' "$out" | grep -c '^setup:v1$')"

  # 7) Create-VPN SNI wizard step invokes the ChaCha20 warning helper
  t "sni chacha20: vpn_wizard_step_sni calls _vpn_warn_sni_chacha20" "1" \
    "$(declare -f vpn_wizard_step_sni | grep -c '_vpn_warn_sni_chacha20')"

  rm -rf "$d"
}
