#!/bin/sh
set -eu
cd "$(dirname "$0")/.."
umask 077
mkdir secrets
cd secrets
mkdir web db portal_a portal_b
issue() {
    MSYS_NO_PATHCONV=1 openssl req -new -newkey rsa:3072 -noenc -subj "/CN=$2" \
        -keyout "$1/key.pem" -out "$1/request.csr" 2>/dev/null
}
issue web localhost
issue . LabCA
sign_self() {
    printf '%s\n' "$2" > extensions
    openssl x509 -req -in "$1/request.csr" -signkey "$1/key.pem" \
        -out "$1/cert.pem" -days 365 -extfile extensions
}
sign_self web 'subjectAltName=DNS:localhost
basicConstraints=critical,CA:FALSE
extendedKeyUsage=serverAuth'
sign_self . 'basicConstraints=critical,CA:TRUE
keyUsage=critical,keyCertSign,cRLSign'
for name in db portal_a portal_b; do
    issue "$name" "$name"
    if [ "$name" = db ]; then
        printf 'subjectAltName=DNS:db\nextendedKeyUsage=serverAuth\n' > extensions
    else
        echo extendedKeyUsage=clientAuth > extensions
    fi
    openssl x509 -req -in "$name/request.csr" -CA cert.pem -CAkey key.pem \
        -days 365 -out "$name/cert.pem" -extfile extensions
    cp cert.pem "$name/ca.pem"
done
chmod 644 web/cert.pem
openssl x509 -in web/cert.pem -noout -fingerprint -sha256
openssl rand -hex 32 > postgres-password
