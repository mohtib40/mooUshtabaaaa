#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
load
lock
verify_images
: "${BACKUP_TO:?GPG fingerprint required}"
[[ $BACKUP_TO =~ ^[A-Fa-f0-9]{40}$ ]] || die 'اثر انگشت نامعتبر'
days=${KEEP_DAYS:-14}
[[ $days =~ ^[1-9][0-9]*$ ]] || die 'مدت نگهداری نامعتبر'
gpg --batch --list-keys "$BACKUP_TO" >/dev/null
dir=${BACKUP_DIR:-$PWD/backups}
mkdir -p "$dir"
[[ $(realpath "$dir")/ != "$(realpath "$STATE")/"* ]] || die 'مسیر پشتیبان باید جدا باشد'
file="$dir/matrix-$(date -u +%Y%m%dT%H%M%SZ).tar.gpg"
scripts/health-check.sh >/dev/null
trap 'start' EXIT
dc stop -t 120
helper 'cd /state; test -s pg/PG_VERSION; test ! -e pg/postmaster.pid; tar --numeric-owner -cf - .' |
  gpg --batch --trust-model always --recipient "$BACKUP_TO" --encrypt -o "$file.partial"
mv "$file.partial" "$file"
start
trap - EXIT
scripts/health-check.sh >/dev/null
echo "$file"
if [[ ${PRUNE:-no} == yes ]]; then
  find "$dir" -maxdepth 1 -type f -name 'matrix-????????T??????Z.tar.gpg' -mtime "+$days" -delete
fi
