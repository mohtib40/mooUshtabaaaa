#!/usr/bin/env bash
set -euo pipefail
umask 077
cd "$(dirname "${BASH_SOURCE[0]}")/.."
die(){ echo "$*" >&2; exit 1; }
dc(){ docker compose "$@"; }
load(){
  [[ -f .env ]] || die 'ابتدا configure.sh را اجرا کنید'
  source .env
  [[ $STATE =~ ^/[a-zA-Z0-9_/-]+$ && $STATE != / && $PORT =~ ^[0-9]+$ ]] || die 'مسیر یا پورت نامعتبر'
}
lock(){
  if [[ ! /proc/$$/fd/9 -ef .matrix.lock ]]; then
    exec 9>>.matrix.lock
  fi
  flock -n 9 || die 'عملیات دیگری در حال اجراست'
}
helper(){
  docker run --pull never --rm --network none -i -v "$STATE:/state" --entrypoint sh postgres:16.16-bookworm -ec "$1"
}
sql(){ dc exec -T db psql -XAt -v ON_ERROR_STOP=1 -U postgres -d synapse -c "$1" </dev/null; }
start(){ dc up -d --pull never --wait --wait-timeout 240; }
image_matches(){
  local ref=$1 id=$2 digest=$3 info actual arch
  info=$(docker image inspect "$ref" --format '{{.Id}} {{.Os}}/{{.Architecture}}') || return 1
  read -r actual arch <<<"$info"
  [[ $actual == "$id" || ( $actual == "${digest#*@}" && $arch == linux/amd64 ) ]]
}
verify_images(){
  diff <(STATE=/tmp PORT=443 dc config --images | sort) <(cut -d' ' -f1 images.lock)
  while read -r image id digest; do
    image_matches "$image" "$id" "$digest" || die "تصویر تأیید نشد: $image"
  done <images.lock
}
pull_images(){
  while read -r image id digest; do
    if ! docker image inspect "$image" >/dev/null 2>&1; then
      docker pull "$digest"
      image_matches "$digest" "$id" "$digest" || die 'شناسه تصویر نامعتبر'
      docker tag "$digest" "$image"
    fi
  done <images.lock
}
