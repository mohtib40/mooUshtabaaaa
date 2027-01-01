#!/usr/bin/env bash
source "$(dirname "$0")/../scripts/common.sh"
verify_images
root=$PWD
lab=$(mktemp -d /tmp/matrix-outage-XXXXXXXX)
export COMPOSE_PROJECT_NAME="matrix-outage-${lab##*-}"
export COMPOSE_PROJECT_NAME=${COMPOSE_PROJECT_NAME,,}
export COMPOSE_FILE=compose.yaml:outage.compose.yaml
cp -r compose.yaml images.lock config scripts "$lab/"
cp tests/outage.compose.yaml "$lab/"
cd "$lab" || exit 1
trap 'dc down --timeout 30' EXIT
cat >.env <<SETTINGS
MATRIX=matrix.outage.test
WEB=chat.outage.test
ADMIN=operator
STATE=$lab/state
PORT=443
SETTINGS
load
openssl req -x509 -newkey rsa:2048 -nodes -subj "/CN=$MATRIX" \
  -addext "subjectAltName=DNS:$MATRIX,DNS:$WEB" -days 2 -out ca.pem -keyout key.pem 2>/dev/null
scripts/configure.sh
SSL_CERT_FILE=$lab/ca.pem scripts/setup-ssl.sh "$lab/ca.pem" "$lab/key.pem"
start
network=$(docker network inspect "${COMPOSE_PROJECT_NAME}_private" -f '{{.Internal}}')
[[ $network == true ]]
for svc in db element synapse nginx; do
  [[ $(docker inspect "$(dc ps -q "$svc")" -f '{{range $k,$v := .NetworkSettings.Networks}}{{$k}}{{end}}') == "${COMPOSE_PROJECT_NAME}_private" ]]
done
[[ -z $(dc port nginx 443 2>/dev/null || true) ]]
for user in alice bob; do
  pass=$(openssl rand -hex 24)
  printf '%s\n' "$pass" | scripts/create-user.sh "$user" --stdin
  printf '%s\n' "$pass" >"$user.password"
done
python3 -c 'import json,pathlib; print(json.dumps({p:pathlib.Path(p).read_text() for p in ["alice.password","bob.password","ca.pem"]}))' |
  dc exec -T synapse sh -ec 'umask 077; cat >/tmp/outage-input.json'
dc cp "$root/tests/outage.py" synapse:/tmp/outage.py
dc exec -T synapse python /tmp/outage.py before
dc stop
start
dc exec -T synapse python /tmp/outage.py after
echo 'Isolated messaging, media and restart OK'
