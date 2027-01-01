#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
load
lock
verify_images
[[ -f ${1:-} && ! -e $STATE && ! -L $STATE ]] || die 'فقط بازیابی در مسیر جدید مجاز است'
running=$(dc ps -aq)
[[ -z $running ]] || die 'ابتدا سرویس‌ها را با down متوقف کنید'
read -rp 'برای بازیابی در مسیر جدید RESTORE بنویسید: ' answer
[[ $answer == RESTORE ]] || exit 1
target=$STATE
STATE=$(mktemp -d "$target.restore.XXXXXXXX")
gpg --decrypt "$1" | helper 'cd /state; tar --numeric-owner -xpf -'
cmp .env "$STATE/settings"
helper 'cd /state; test "$(cat pg/PG_VERSION)" = 16; test -s data/server.signing.key; { test -s tls/active.pem || test -s tls/key.pem; }; test -s homeserver.yaml'
mv -T "$STATE" "$target"
STATE=$target
start
scripts/health-check.sh
