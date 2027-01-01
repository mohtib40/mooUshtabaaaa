#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
lock
load
read -rp 'پس از پشتیبان‌گیری و بررسی نسخه‌ها UPDATE بنویسید: ' answer
[[ $answer == UPDATE ]] || exit 1
[[ ${1:-} == --offline ]] || pull_images
verify_images
scripts/configure.sh
dc up --pull never -d --force-recreate --wait --wait-timeout 240
scripts/health-check.sh
