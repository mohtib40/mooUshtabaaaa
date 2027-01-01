#!/usr/bin/env bash
source "$(dirname "$0")/../scripts/common.sh"
load
verify_images
scripts/health-check.sh >/dev/null
net=$(docker inspect "$(dc ps -q synapse)" -f '{{range $k,$v := .NetworkSettings.Networks}}{{$k}}{{end}}')
[[ $(docker network inspect "$net" -f '{{.Internal}}') == true ]]
for svc in db element synapse; do
  [[ $(docker inspect "$(dc ps -q "$svc")" -f '{{range $k,$v := .NetworkSettings.Networks}}{{$k}}{{end}}') == "$net" ]]
done
# Isolate a second copy of the proxy without touching host routes or SSH.
id=$(docker run -d --rm --pull never --network "$net" --network-alias offline-proxy --volumes-from "$(dc ps -q nginx):ro" nginx:1.30.9-alpine)
trap 'docker stop "$id" >/dev/null' EXIT
ca=${CURL_CA_BUNDLE:-/etc/ssl/certs/ca-certificates.crt}
dc exec -T synapse python -c '
import socket,sys,ssl,time,http.client
ctx=ssl.create_default_context(cadata=sys.stdin.read())
assert not any(line.split()[1]=="00000000" for line in open("/proc/net/route").readlines()[1:])
for host,path,expected in [(sys.argv[1],"/_matrix/client/versions",b"versions"),(sys.argv[2],"/",b"<title>Element</title>")]:
    for i in range(20):
        try:
            sock=socket.create_connection(("offline-proxy",443),3)
            break
        except OSError:
            if i==19: raise
            time.sleep(1)
    conn=http.client.HTTPSConnection(host,timeout=10)
    conn.sock=ctx.wrap_socket(sock,server_hostname=host)
    conn.request("GET",path)
    r=conn.getresponse()
    assert r.status==200 and expected in r.read()
    conn.close()
print("Internal-only HTTPS OK")
' "$MATRIX" "$WEB" <"$ca"
