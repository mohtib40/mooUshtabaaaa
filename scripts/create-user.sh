#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
load
verify_images
lock
user=${1:-}
[[ $user =~ ^[a-z][a-z0-9_-]{0,31}$ ]] || die 'نام کاربری نامعتبر'
role=--no-admin
if [[ $user == "$ADMIN" ]]; then
  role=--admin
else
  count=$(sql "SELECT count(*) FROM users WHERE admin=0 AND deactivated=0 AND is_guest=0")
  [[ $count =~ ^[0-5]$ ]] || die 'ظرفیت شش کاربر تکمیل است'
fi
args=()
tty=()
if [[ ${2:-} == --stdin ]]; then tty=(-T); args=(--password-file /dev/stdin); fi
dc exec "${tty[@]}" synapse register_new_matrix_user -c /data/homeserver.yaml -u "$user" "$role" "${args[@]}" http://127.0.0.1:8008
