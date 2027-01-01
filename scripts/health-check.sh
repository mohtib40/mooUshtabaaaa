#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
load
[[ $(sql 'SELECT 1') == 1 ]]
dc exec -T nginx nginx -t
for host in "$MATRIX" "$WEB"; do
  curl -fsS --retry 5 --retry-connrefused --max-time 10 --noproxy '*' --resolve "$host:$PORT:127.0.0.1" "https://$host:$PORT/$(if [[ $host == "$MATRIX" ]]; then echo _matrix/client/versions; fi)" |
    grep -E '"versions"|<title>Element</title>'
done
