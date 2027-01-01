#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
load
if (( $# != 2 )); then
  read -rp 'مسیر کامل زنجیره گواهی: ' cert
  read -rp 'مسیر کامل کلید خصوصی: ' key
else
  cert=$1 key=$2
fi
for host in "$MATRIX" "$WEB"; do
  openssl verify -purpose sslserver -verify_hostname "$host" -untrusted "$cert" "$cert"
done
openssl x509 -in "$cert" -checkend 86400 -noout
openssl pkey -in "$key" -passin pass: -pubout >/dev/null
diff <(openssl x509 -in "$cert" -pubkey -noout) <(openssl pkey -in "$key" -passin pass: -pubout)
install -m600 "$cert" "$STATE/tls/fullchain.pem.new"
install -m600 "$key" "$STATE/tls/key.pem.new"
for f in fullchain.pem key.pem; do mv "$STATE/tls/$f.new" "$STATE/tls/$f"; done
if [[ -n $(dc ps -q nginx) ]]; then
  dc exec -T nginx nginx -t
  dc exec -T nginx nginx -s reload
fi
