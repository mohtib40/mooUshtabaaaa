#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
load
dc ps -a
df -h "$STATE"
openssl x509 -in "$STATE/tls/fullchain.pem" -noout -dates -checkend 2592000
