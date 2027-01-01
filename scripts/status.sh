#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
load
failed=0
dc ps -a
for service in db synapse element nginx; do
  id=$(dc ps -aq "$service")
  if [[ -z $id ]]; then
    echo "سرویس موجود نیست: $service" >&2
    failed=1
    continue
  fi
  state=$(docker inspect -f '{{.State.Status}}{{if .State.Health}}/{{.State.Health.Status}}{{end}}' "$id")
  case $service:$state in
    nginx:running|*:running/healthy) ;;
    *) echo "سرویس ناسالم: $service ($state)" >&2; failed=1 ;;
  esac
done
df -h "$STATE"
usage=$(df -P "$STATE" | awk 'NR==2 {sub(/%/,"",$5); print $5}')
if (( usage >= 90 )); then
  echo "هشدار بحرانی دیسک: $usage%" >&2
  failed=1
elif (( usage >= 80 )); then
  echo "هشدار دیسک: $usage%" >&2
fi
if ! scripts/health-check.sh >/dev/null; then failed=1; fi
if ! dc exec -T -u 991:991 synapse sh -ec 'test -d /data/media; f=$(mktemp /data/media/.health.XXXXXXXX); rm -f "$f"'; then
  echo 'نوشتن در رسانه ناموفق است' >&2
  failed=1
fi
age=${BACKUP_MAX_HOURS:-36}
[[ $age =~ ^[1-9][0-9]{0,4}$ ]] || die 'مقدار BACKUP_MAX_HOURS نامعتبر'
dir=${BACKUP_DIR:-$PWD/backups}
newest=
if [[ -d $dir ]]; then
  newest=$(find "$dir" -maxdepth 1 -type f -size +0c -name 'matrix-????????T??????Z.tar.gpg' -printf '%T@\n' | awk '$1 > newest {newest=$1} END {if (newest) print newest}')
fi
if [[ ! $newest ]] || (( $(date +%s) - ${newest%%.*} > age * 3600 )); then
  echo "پشتیبان کامل در $age ساعت اخیر پیدا نشد" >&2
  failed=1
fi
if ! scripts/certificate-check.sh; then failed=1; fi
exit "$failed"
