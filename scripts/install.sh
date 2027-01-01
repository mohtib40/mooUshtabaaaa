#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
lock
if [[ ${1:-} != --offline ]]; then
  pull_images
fi
verify_images
scripts/configure.sh
load
[[ -s $STATE/tls/active.pem ]] || scripts/setup-ssl.sh
dc up -d --pull never --wait --wait-timeout 120 db
dc exec -T db psql -X -v ON_ERROR_STOP=1 -U postgres -d postgres <"$STATE/init.sql" >/dev/null
start
scripts/health-check.sh
if [[ $(sql "SELECT count(*) FROM users WHERE name='@$ADMIN:$MATRIX' AND admin=1") == 0 ]]; then
  scripts/create-user.sh "$ADMIN"
fi
