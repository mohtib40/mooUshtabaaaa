#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
load
cert=$STATE/tls/active.pem
[[ -s $cert ]] || cert=$STATE/tls/fullchain.pem
expires=$(openssl x509 -in "$cert" -noout -enddate)
remaining=$(( $(date -d "${expires#*=}" +%s) - $(date +%s) ))
echo "$expires"
for threshold in 0 7 14 30; do
  if (( remaining <= threshold * 86400 )); then
    echo "هشدار اعتبار TLS: $threshold روز یا کمتر" >&2
    if (( threshold <= 7 )); then exit 1; fi
    break
  fi
done
