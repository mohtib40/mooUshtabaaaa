#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
verify_images
if [[ ! -f .env ]]; then
  read -rp 'دامنه ماتریکس: ' MATRIX
  read -rp 'دامنه وب: ' WEB
  read -rp 'نام مدیر: ' ADMIN
  read -rp 'مسیر داده [/srv/private-matrix]: ' STATE
  STATE=${STATE:-/srv/private-matrix}
  PORT=443
  fresh=1
else
  load
fi
for h in "$MATRIX" "$WEB"; do
  [[ $h =~ ^([a-z0-9]([a-z0-9-]{0,61}[a-z0-9])?\.)+[a-z]{2,63}$ && ${#h} -le 253 ]] || die 'دامنه نامعتبر'
done
[[ $MATRIX != "$WEB" && $ADMIN =~ ^[a-z][a-z0-9_-]{0,31}$ && $STATE =~ ^/[a-zA-Z0-9_/-]+$ && $STATE != / ]] || die 'تنظیمات نامعتبر'
if [[ ${fresh:-} ]]; then
  printf 'MATRIX=%s\nWEB=%s\nADMIN=%s\nSTATE=%s\nPORT=443\n' "$MATRIX" "$WEB" "$ADMIN" "$STATE" >.env
fi
chmod 600 .env
if [[ ! -d $STATE ]]; then mkdir -m 700 -p "$STATE"; fi
[[ $(stat -c %a "$STATE") == 700 && ! -L $STATE ]] || die 'مسیر داده باید خصوصی باشد'
if [[ ! -e $STATE/settings ]]; then
  [[ -z $(ls -A "$STATE") ]] || die 'مسیر خالی لازم است'
  cp .env "$STATE/settings"
  for key in PASSWORD REGISTER MACAROON FORM; do
    printf '%s=%s\n' "$key" "$(openssl rand -hex 32)" >>"$STATE/secrets"
  done
  openssl rand -hex 32 >"$STATE/root-password"
  mkdir "$STATE"/{tls,data,pg}
  docker run --rm --pull never --network none --entrypoint python matrixdotorg/synapse:v1.167.1 -c 'import sys
from signedjson.key import generate_signing_key, write_signing_keys
write_signing_keys(sys.stdout,[generate_signing_key("local1")])' >"$STATE/data/server.signing.key"
fi
cmp .env "$STATE/settings" || die 'تنظیمات اولیه تغییر کرده است'
source "$STATE/secrets"
cd "$STATE"
printf "CREATE ROLE synapse LOGIN PASSWORD '%s';\nCREATE DATABASE synapse OWNER synapse;\n" "$PASSWORD" >init.sql
python3 - "$OLDPWD" "$MATRIX" "$WEB" <<'PY'
import sys,pathlib
root,matrix,web=sys.argv[1:]
values=dict(line.split('=',1) for line in open('secrets').read().splitlines())
values.update(MATRIX=matrix,WEB=web)
for path in pathlib.Path(root,'config').glob('*/*'):
    if path.name not in ('site.conf','homeserver.yaml','config.json'): continue
    s=path.read_text()
    for key,val in values.items(): s=s.replace('@'+key+'@',val)
    pathlib.Path(path.name).write_text(s)
PY
chmod 644 config.json
cd - >/dev/null
helper 'cd /state; test -s data/server.signing.key; test -s root-password
chown 991:991 data data/server.signing.key
chgrp 991 homeserver.yaml
chgrp 999 root-password init.sql
chmod 640 homeserver.yaml root-password init.sql
chmod 600 data/server.signing.key'
