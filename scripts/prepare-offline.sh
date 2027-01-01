#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
out=${1:?absolute output directory required}
[[ $out == /* && ! -e $out ]] || die 'مسیر جدید لازم است'
pull_images
verify_images
mkdir -m700 "$out"
cp --parents .env.example .gitignore README.md AGENTS.md compose.yaml images.lock config/{nginx/site.conf,element/config.json,synapse/homeserver.yaml} scripts/{backup,common,configure,create-user,health-check,install,install-offline,prepare-offline,restore,setup-ssl,status,update}.sh tests/{api.py,config-validation.sh,integration-test.sh,outage-test.sh} docs/{architecture,backup-and-restore,installation,offline-installation,outage-operation,security,troubleshooting,user-guide-android,user-guide-ios}.md "$out"
mapfile -t images < <(cut -d' ' -f1 images.lock)
docker save -o "$out/images.tar" "${images[@]}"
cd "$out"
find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
sha256sum SHA256SUMS
