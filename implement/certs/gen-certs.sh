#!/usr/bin/env bash
set -euo pipefail

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
OUT_DIR="${SCRIPT_DIR}/out"
TMP_DIR="$(mktemp -d)"

cleanup() {
  rm -rf "$TMP_DIR"
}
trap cleanup EXIT

if ! command -v openssl >/dev/null 2>&1; then
  echo "Error: openssl is required but not installed." >&2
  exit 1
fi

mkdir -p "$OUT_DIR"

CA_EXT="${TMP_DIR}/ca.cnf"
INTER_EXT="${TMP_DIR}/intermediate.cnf"
SERVER_EXT="${TMP_DIR}/server.cnf"

cat >"$CA_EXT" <<'EOF'
[req]
default_bits = 4096
prompt = no
default_md = sha256
distinguished_name = dn
x509_extensions = v3_ca

[dn]
C = VN
O = WebSec Pentest Lab
CN = WebSec Pentest Lab Root CA

[v3_ca]
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid:always,issuer
basicConstraints = critical, CA:TRUE
keyUsage = critical, keyCertSign, cRLSign
EOF

cat >"$INTER_EXT" <<'EOF'
[req]
default_bits = 4096
prompt = no
default_md = sha256
distinguished_name = dn

[dn]
C = VN
O = WebSec Pentest Lab
CN = WebSec Pentest Lab Intermediate CA

[v3_intermediate_ca]
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid:always,issuer
basicConstraints = critical, CA:TRUE, pathlen:0
keyUsage = critical, keyCertSign, cRLSign
EOF

cat >"$SERVER_EXT" <<'EOF'
[req]
default_bits = 2048
prompt = no
default_md = sha256
distinguished_name = dn

[dn]
C = VN
O = WebSec Pentest Lab
CN = localhost

[v3_req]
subjectKeyIdentifier = hash
authorityKeyIdentifier = keyid,issuer
basicConstraints = critical, CA:FALSE
keyUsage = critical, digitalSignature, keyEncipherment
extendedKeyUsage = serverAuth
subjectAltName = @alt_names

[alt_names]
DNS.1 = localhost
IP.1 = 127.0.0.1
EOF

echo "[1/4] Generating local Root CA..."
openssl genrsa -out "${OUT_DIR}/ca.key" 4096
openssl req -x509 -new -nodes -key "${OUT_DIR}/ca.key" -sha256 -days 3650 \
  -config "$CA_EXT" -out "${OUT_DIR}/ca.crt"

echo "[2/4] Generating Intermediate CA signed by Root CA..."
openssl genrsa -out "${OUT_DIR}/intermediate.key" 4096
openssl req -new -key "${OUT_DIR}/intermediate.key" -config "$INTER_EXT" -out "${TMP_DIR}/intermediate.csr"
openssl x509 -req -in "${TMP_DIR}/intermediate.csr" \
  -CA "${OUT_DIR}/ca.crt" -CAkey "${OUT_DIR}/ca.key" -CAcreateserial \
  -CAserial "${TMP_DIR}/ca.srl" \
  -out "${OUT_DIR}/intermediate.crt" -days 1825 -sha256 \
  -extfile "$INTER_EXT" -extensions v3_intermediate_ca

# RSA 2048 allows both baseline static RSA (TLS_RSA_*) and hardened ECDHE-RSA / TLS 1.3 profiles.
echo "[3/4] Generating server private key and CSR..."
openssl genrsa -out "${OUT_DIR}/server.key" 2048
openssl req -new -key "${OUT_DIR}/server.key" -config "$SERVER_EXT" -out "${TMP_DIR}/server.csr"

echo "[4/4] Signing server certificate via Intermediate CA (365 days, SAN: DNS:localhost, IP:127.0.0.1)..."
openssl x509 -req -in "${TMP_DIR}/server.csr" \
  -CA "${OUT_DIR}/intermediate.crt" -CAkey "${OUT_DIR}/intermediate.key" -CAcreateserial \
  -CAserial "${TMP_DIR}/inter.srl" \
  -out "${OUT_DIR}/server.crt" -days 365 -sha256 \
  -extfile "$SERVER_EXT" -extensions v3_req

# Per RFC 8446 section 4.4.2, omit the self-signed Root CA from fullchain.pem.
cat "${OUT_DIR}/server.crt" "${OUT_DIR}/intermediate.crt" > "${OUT_DIR}/fullchain.pem"

chmod 600 "${OUT_DIR}/ca.key" "${OUT_DIR}/intermediate.key" "${OUT_DIR}/server.key"
chmod 644 "${OUT_DIR}/ca.crt" "${OUT_DIR}/intermediate.crt" "${OUT_DIR}/server.crt" "${OUT_DIR}/fullchain.pem"

echo "2-tier PKI certificates generated in: ${OUT_DIR}"
openssl verify -CAfile "${OUT_DIR}/ca.crt" -untrusted "${OUT_DIR}/intermediate.crt" "${OUT_DIR}/server.crt"
openssl x509 -in "${OUT_DIR}/server.crt" -noout -subject -issuer -dates -ext subjectAltName -fingerprint -sha256
