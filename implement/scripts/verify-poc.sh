#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
LAB_DIR="$(cd "${SCRIPT_DIR}/.." && pwd)"
CA_CERT="${LAB_DIR}/certs/out/ca.crt"
LEGACY_CONF="${LAB_DIR}/nginx/openssl-legacy.cnf"

if [[ -f "${LAB_DIR}/.env" ]]; then
  set -a
  # shellcheck disable=SC1091
  source "${LAB_DIR}/.env"
  set +a
fi

NGINX_BASELINE_PORT="${NGINX_BASELINE_PORT:-8443}"
APACHE_BASELINE_PORT="${APACHE_BASELINE_PORT:-8444}"
NGINX_HARDENED_PORT="${NGINX_HARDENED_PORT:-9443}"
APACHE_HARDENED_PORT="${APACHE_HARDENED_PORT:-9444}"
HTTP_DEMO_PORT="${HTTP_DEMO_PORT:-8080}"

for cmd in openssl curl grep; do
  if ! command -v "$cmd" >/dev/null 2>&1; then
    echo "Error: Required command '${cmd}' is not installed." >&2
    exit 1
  fi
done

if [[ ! -f "$CA_CERT" ]]; then
  echo "Error: CA certificate not found at '${CA_CERT}'. Run '${LAB_DIR}/certs/gen-certs.sh' first." >&2
  exit 1
fi

PASS_COUNT=0
FAIL_COUNT=0

record_pass() {
  echo "[PASS] $1"
  PASS_COUNT=$((PASS_COUNT + 1))
}

record_fail() {
  echo "[FAIL] $1" >&2
  FAIL_COUNT=$((FAIL_COUNT + 1))
}

_is_tcp_reachable() {
  local port="$1"
  timeout 2 bash -c "exec 3<>/dev/tcp/127.0.0.1/${port}" >/dev/null 2>&1
}

check_tls_expect_accept() {
  local label="$1"
  local port="$2"
  shift 2
  if ! _is_tcp_reachable "$port"; then
    record_fail "${label} (127.0.0.1:${port} unreachable)"
    return
  fi
  if OPENSSL_CONF="$LEGACY_CONF" openssl s_client -connect "127.0.0.1:${port}" -servername localhost "$@" </dev/null >/dev/null 2>&1; then
    record_pass "$label"
  else
    record_fail "$label"
  fi
}

check_tls_expect_reject() {
  local label="$1"
  local port="$2"
  shift 2
  if ! _is_tcp_reachable "$port"; then
    record_fail "${label} (127.0.0.1:${port} unreachable)"
    return
  fi
  if OPENSSL_CONF="$LEGACY_CONF" openssl s_client -connect "127.0.0.1:${port}" -servername localhost "$@" </dev/null >/dev/null 2>&1; then
    record_fail "$label (unexpectedly accepted)"
  else
    record_pass "$label"
  fi
}

check_incomplete_chain_expect_fail() {
  local name="$1"
  local port="$2"
  if ! _is_tcp_reachable "$port"; then
    record_fail "${name} strict CA chain check (127.0.0.1:${port} unreachable)"
    return
  fi
  if openssl s_client -connect "127.0.0.1:${port}" -servername localhost -CAfile "$CA_CERT" -verify_return_error </dev/null >/dev/null 2>&1; then
    record_fail "${name} unexpectedly passed strict CA chain check without intermediate"
  else
    record_pass "${name} fails strict CA chain check (incomplete leaf-only chain)"
  fi
}

echo "=== 1. TLS 1.0 Downgrade & Weak Static-RSA Cipher PoCs ==="
check_tls_expect_accept "nginx-baseline (:${NGINX_BASELINE_PORT}) accepts legacy TLS 1.0" "$NGINX_BASELINE_PORT" -tls1
check_tls_expect_accept "apache-baseline (:${APACHE_BASELINE_PORT}) accepts legacy TLS 1.0" "$APACHE_BASELINE_PORT" -tls1
check_tls_expect_reject "nginx-hardened (:${NGINX_HARDENED_PORT}) rejects TLS 1.0" "$NGINX_HARDENED_PORT" -tls1
check_tls_expect_reject "apache-hardened (:${APACHE_HARDENED_PORT}) rejects TLS 1.0" "$APACHE_HARDENED_PORT" -tls1
check_tls_expect_reject "nginx-hardened (:${NGINX_HARDENED_PORT}) rejects TLS 1.1" "$NGINX_HARDENED_PORT" -tls1_1
check_tls_expect_reject "apache-hardened (:${APACHE_HARDENED_PORT}) rejects TLS 1.1" "$APACHE_HARDENED_PORT" -tls1_1

check_tls_expect_accept "nginx-baseline accepts static RSA AES128-SHA (non-PFS)" "$NGINX_BASELINE_PORT" -tls1_2 -cipher 'AES128-SHA:@SECLEVEL=0'
check_tls_expect_accept "apache-baseline accepts static RSA AES128-SHA (non-PFS)" "$APACHE_BASELINE_PORT" -tls1_2 -cipher 'AES128-SHA:@SECLEVEL=0'
check_tls_expect_reject "nginx-hardened rejects static RSA AES128-SHA" "$NGINX_HARDENED_PORT" -tls1_2 -cipher 'AES128-SHA:@SECLEVEL=0'
check_tls_expect_reject "apache-hardened rejects static RSA AES128-SHA" "$APACHE_HARDENED_PORT" -tls1_2 -cipher 'AES128-SHA:@SECLEVEL=0'

echo "=== 2. TLS 1.3 & 2-Tier CA Chain Verification ==="
check_incomplete_chain_expect_fail "nginx-baseline" "$NGINX_BASELINE_PORT"
check_incomplete_chain_expect_fail "apache-baseline" "$APACHE_BASELINE_PORT"

if openssl s_client -connect "127.0.0.1:${NGINX_HARDENED_PORT}" -servername localhost -tls1_3 -CAfile "$CA_CERT" -verify_return_error </dev/null >/dev/null 2>&1; then
  record_pass "nginx-hardened completes TLS 1.3 with valid 2-tier CA chain"
else
  record_fail "nginx-hardened TLS 1.3 + CA verification failed"
fi

if openssl s_client -connect "127.0.0.1:${APACHE_HARDENED_PORT}" -servername localhost -tls1_3 -CAfile "$CA_CERT" -verify_return_error </dev/null >/dev/null 2>&1; then
  record_pass "apache-hardened completes TLS 1.3 with valid 2-tier CA chain"
else
  record_fail "apache-hardened TLS 1.3 + CA verification failed"
fi

check_early_data_reject() {
  local label="$1"
  local port="$2"
  if ! _is_tcp_reachable "$port"; then
    record_fail "${label} (127.0.0.1:${port} unreachable)"
    return
  fi
  local tmp_dir
  tmp_dir="$(mktemp -d)"
  printf 'GET / HTTP/1.1\r\nHost: localhost\r\nConnection: close\r\n\r\n' > "${tmp_dir}/early.txt"
  (sleep 1) | openssl s_client -connect "127.0.0.1:${port}" -servername localhost -tls1_3 \
    -CAfile "$CA_CERT" -sess_out "${tmp_dir}/sess.pem" -quiet >/dev/null 2>&1 || true
  if [[ ! -s "${tmp_dir}/sess.pem" ]]; then
    rm -rf "$tmp_dir"
    record_pass "${label} (no TLS 1.3 session ticket issued; 0-RTT disabled)"
    return
  fi
  local out
  out="$(openssl s_client -connect "127.0.0.1:${port}" -servername localhost -tls1_3 \
    -CAfile "$CA_CERT" -sess_in "${tmp_dir}/sess.pem" -early_data "${tmp_dir}/early.txt" </dev/null 2>&1 || true)"
  rm -rf "$tmp_dir"
  if grep -qi "early data was accepted" <<<"$out"; then
    record_fail "${label} (0-RTT early data was accepted)"
  elif grep -qiE "early data was not sent|server did not accept early data|no early data" <<<"$out"; then
    record_pass "$label"
  else
    record_fail "${label} (unable to confirm 0-RTT rejection)"
  fi
}

check_early_data_reject "nginx-hardened (:${NGINX_HARDENED_PORT}) rejects TLS 1.3 0-RTT early_data" "$NGINX_HARDENED_PORT"

echo "=== 3. HTTP Headers, HSTS, Compression (BREACH), Cookies & Plaintext HTTP ==="
if curl -fsS "http://localhost:${HTTP_DEMO_PORT}/" | grep -qi "Student Portal"; then
  record_pass "HTTP comparison endpoint http://localhost:${HTTP_DEMO_PORT}/ serves plaintext portal"
else
  record_fail "HTTP comparison endpoint http://localhost:${HTTP_DEMO_PORT}/ unreachable"
fi

CURL_CA_FLAGS=(--cacert "$CA_CERT")
if curl --version 2>/dev/null | grep -qi schannel; then
  CURL_CA_FLAGS+=(--ssl-no-revoke)
fi

check_headers() {
  local name="$1"
  local port="$2"
  local mode="$3"
  local headers

  if [[ "$mode" == "baseline" ]]; then
    # Baseline serves leaf-only server.crt (missing intermediate), so -k is required to inspect HTTP headers.
    if ! headers="$(curl -skSD - -o /dev/null -H "Accept-Encoding: gzip" "https://localhost:${port}/")"; then
      record_fail "${name} (https://localhost:${port}/) unreachable over HTTPS"
      return
    fi
  else
    if ! headers="$(curl -sSD - -o /dev/null -H "Accept-Encoding: gzip" "${CURL_CA_FLAGS[@]}" "https://localhost:${port}/")"; then
      record_fail "${name} (https://localhost:${port}/) failed HTTPS request or CA chain verification"
      return
    fi
  fi

  if [[ "$mode" == "baseline" ]]; then
    if grep -qi "^strict-transport-security:" <<<"$headers"; then
      record_fail "${name} unexpectedly sends HSTS"
    else
      record_pass "${name} omits HSTS (expected baseline finding)"
    fi
    if grep -qi "^content-encoding:.*gzip" <<<"$headers"; then
      record_pass "${name} enables HTTP gzip compression (BREACH context)"
    else
      record_fail "${name} did not emit gzip compression"
    fi
    if grep -qi "^set-cookie:.*secure" <<<"$headers"; then
      record_fail "${name} unexpectedly sets Secure cookie flag"
    else
      record_pass "${name} emits cookie without Secure flag (expected baseline finding)"
    fi
  else
    if grep -qi "^strict-transport-security:" <<<"$headers"; then
      record_pass "${name} sends Strict-Transport-Security"
    else
      record_fail "${name} missing Strict-Transport-Security"
    fi
    if grep -qi "^content-encoding:.*gzip" <<<"$headers"; then
      record_fail "${name} unexpectedly enables gzip compression"
    else
      record_pass "${name} disables HTTP compression"
    fi
    if grep -qi "^set-cookie:.*secure" <<<"$headers" && grep -qi "^set-cookie:.*httponly" <<<"$headers"; then
      record_pass "${name} enforces Secure and HttpOnly cookie flags"
    else
      record_fail "${name} missing Secure/HttpOnly cookie flags"
    fi
  fi
}

check_headers "nginx-baseline" "$NGINX_BASELINE_PORT" "baseline"
check_headers "apache-baseline" "$APACHE_BASELINE_PORT" "baseline"
check_headers "nginx-hardened" "$NGINX_HARDENED_PORT" "hardened"
check_headers "apache-hardened" "$APACHE_HARDENED_PORT" "hardened"

echo "=== Summary: ${PASS_COUNT} passed, ${FAIL_COUNT} failed ==="
if [[ "$FAIL_COUNT" -ne 0 ]]; then
  exit 1
fi
