set -eu
install -o portal -m 600 /cert/key.pem /tmp/client.key
install -o portal -m 600 /cert/ca.pem /tmp/ca.pem
install -o portal -m 600 /cert/cert.pem /tmp/cert.pem
chown portal:"$SOCKET_GROUP" /socket
chmod 2750 /socket
exec gunicorn --user portal --group "$SOCKET_GROUP" --workers 2 --umask 007 --bind unix:/socket/app.sock app:app
