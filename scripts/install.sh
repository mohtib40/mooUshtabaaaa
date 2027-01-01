#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
if [[ ${1:-} != --offline ]]; then
  pull_images
fi
verify_images
scripts/configure.sh
load
[[ -s $STATE/tls/key.pem ]] || scripts/setup-ssl.sh
start
scripts/health-check.sh
if [[ $(sql "SELECT count(*) FROM users WHERE name='@$ADMIN:$MATRIX' AND admin=1") == 0 ]]; then
  scripts/create-user.sh "$ADMIN"
fi
