#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
out=${1:?absolute output directory required}
[[ $out == /* && ! -e $out ]] || die 'مسیر جدید لازم است'
pull_images
verify_images
mkdir -m700 "$out"
cp --parents .env.example .gitignore README.md AGENTS.md compose.yaml images.lock config/{nginx/site.conf,element/config.json,synapse/homeserver.yaml} config/systemd/*.{service,timer} scripts/{backup,certificate-check,common,configure,create-user,health-check,install,install-offline,prepare-offline,restore,setup-ssl,status,update}.sh tests/{api.py,outage.py,outage.compose.yaml,element-browser.py,config-validation.sh,integration-test.sh,outage-test.sh} docs/{architecture,backup-and-restore,installation,maintenance,offline-installation,outage-operation,security,troubleshooting,user-guide-android,user-guide-ios}.md "$out"
mapfile -t images < <(cut -d' ' -f1 images.lock)
docker save -o "$out/images.tar" "${images[@]}"
cd "$out" || exit 1
find . -type f ! -name SHA256SUMS -print0 | sort -z | xargs -0 sha256sum > SHA256SUMS
sha256sum SHA256SUMS
