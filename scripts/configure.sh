#!/usr/bin/env bash
source "$(dirname "$0")/common.sh"
lock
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
  printf 'MATRIX=%s\nWEB=%s\nADMIN=%s\nSTATE=%s\nPORT=%s\n' "$MATRIX" "$WEB" "$ADMIN" "$STATE" "$PORT" >.env.new
  mv -T .env.new .env
fi
chmod 600 .env
if [[ ! -d $STATE ]]; then mkdir -p "$STATE" && chmod 700 "$STATE"; fi
[[ $(stat -c %a "$STATE") == 700 && ! -L $STATE ]] || die 'مسیر داده باید خصوصی باشد'
if [[ ! -e $STATE/settings ]]; then
  [[ -z $(find "$STATE" -mindepth 1 -maxdepth 1 ! -name .settings.new -print -quit) ]] || die 'مسیر خالی لازم است'
  cp .env "$STATE/.settings.new"
  mv -T "$STATE/.settings.new" "$STATE/settings"
fi
cmp .env "$STATE/settings" || die 'تنظیمات اولیه تغییر کرده است'
mkdir -p "$STATE"/{tls,data,pg}
if [[ -e $STATE/tls/.rollback.pem || -e $STATE/tls/.first-tls ]]; then
  scripts/setup-ssl.sh --recover-only
fi
initialized=$(helper 'find /state/pg -mindepth 1 -maxdepth 1 -print -quit; test ! -d /state/data/media || echo media')
for key in PASSWORD REGISTER MACAROON FORM; do
  if ! grep -q "^$key=" "$STATE/secrets" 2>/dev/null; then
    [[ -z $initialized ]] || die "راز موجود نیست: $key"
    value=$(openssl rand -hex 32)
    { if [[ -f $STATE/secrets ]]; then cat "$STATE/secrets"; fi; printf '%s=%s\n' "$key" "$value"; } >"$STATE/.secrets.new"
    mv -T "$STATE/.secrets.new" "$STATE/secrets"
  fi
  [[ $(grep -c "^$key=" "$STATE/secrets") == 1 ]] &&
    grep -qxE "$key=[0-9a-f]{64}" "$STATE/secrets" || die "راز نامعتبر: $key"
done
if [[ ! -e $STATE/root-password ]]; then
  [[ -z $initialized ]] || die 'گذرواژهٔ پایگاه موجود نیست'
  openssl rand -hex 32 >"$STATE/.root-password.new"
  mv -T "$STATE/.root-password.new" "$STATE/root-password"
fi
grep -qxE '[0-9a-f]{64}' "$STATE/root-password" || die 'گذرواژهٔ پایگاه نامعتبر است'
signing_key=$(helper 'if test -s /state/data/server.signing.key; then echo present; else echo missing; fi')
if [[ $signing_key == missing ]]; then
  [[ -z $initialized ]] || die 'کلید امضای موجود پیدا نشد'
  docker run --rm --pull never --network none -v "$STATE:/state" --entrypoint python matrixdotorg/synapse:v1.167.1 -c 'import os
from pathlib import Path
from signedjson.key import generate_signing_key, write_signing_keys
key = Path("/state/data/server.signing.key")
tmp = Path("/state/.signing.new")
os.umask(0o077)
if not key.exists() or key.stat().st_size == 0:
    with tmp.open("w") as f:
        write_signing_keys(f, [generate_signing_key("local1")])
    os.replace(tmp, key)'
fi
if [[ ! -e $STATE/tls/active.pem && -s $STATE/tls/fullchain.pem && -s $STATE/tls/key.pem ]]; then
  { cat "$STATE/tls/fullchain.pem"; printf '\n'; cat "$STATE/tls/key.pem"; } >"$STATE/tls/.candidate.pem"
  mv -T "$STATE/tls/.candidate.pem" "$STATE/tls/active.pem"
fi
source "$STATE/secrets"
cd "$STATE" || exit 1
cat >.init.sql.new <<SQL
SELECT 'CREATE ROLE synapse LOGIN PASSWORD ''$PASSWORD'''
WHERE NOT EXISTS (SELECT FROM pg_roles WHERE rolname = 'synapse') \gexec
SELECT 'CREATE DATABASE synapse OWNER synapse'
WHERE NOT EXISTS (SELECT FROM pg_database WHERE datname = 'synapse') \gexec
SQL
if cmp -s .init.sql.new init.sql; then
  rm -f .init.sql.new
else
  mv -T .init.sql.new init.sql
fi
python3 - "$OLDPWD" "$MATRIX" "$WEB" <<'PY'
import sys,pathlib
root,matrix,web=sys.argv[1:]
values=dict(line.split('=',1) for line in open('secrets').read().splitlines())
values.update(MATRIX=matrix,WEB=web)
for path in pathlib.Path(root,'config').glob('*/*'):
    if path.name not in ('site.conf','homeserver.yaml','config.json'): continue
    s=path.read_text()
    for key,val in values.items(): s=s.replace('@'+key+'@',val)
    dest = pathlib.Path(path.name)
    if dest.exists() and dest.read_text() == s:
        continue
    temp = dest.with_name('.' + dest.name + '.new')
    temp.write_text(s)
    temp.replace(dest)
PY
chmod 644 config.json
cd - >/dev/null || exit 1
helper 'cd /state; test -s data/server.signing.key; test -s root-password
chown 991:991 data data/server.signing.key
chgrp 991 homeserver.yaml
chgrp 999 root-password init.sql
chmod 640 homeserver.yaml root-password init.sql
chmod 600 data/server.signing.key'
