set -eu
install -d -o postgres -m 700 /run/tls
for file in ca cert key; do
    install -o postgres -m 600 /cert/$file.pem /run/tls/$file.pem
done
exec docker-entrypoint.sh postgres -c ssl=on -c ssl_cert_file=/run/tls/cert.pem \
    -c ssl_key_file=/run/tls/key.pem -c ssl_ca_file=/run/tls/ca.pem \
    -c ssl_min_protocol_version=TLSv1.2 \
    -c ssl_prefer_server_ciphers=on \
    -c ssl_ciphers=ECDHE-ECDSA-AES128-GCM-SHA256:ECDHE-RSA-AES128-GCM-SHA256:ECDHE-ECDSA-AES256-GCM-SHA384:ECDHE-RSA-AES256-GCM-SHA384:ECDHE-ECDSA-CHACHA20-POLY1305:ECDHE-RSA-CHACHA20-POLY1305 \
    -c hba_file=/config/pg_hba.conf
