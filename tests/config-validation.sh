#!/usr/bin/env bash
source "$(dirname "$0")/../scripts/common.sh"
for f in scripts/*.sh tests/*.sh; do bash -n "$f"; done
export STATE=/tmp/private-check PORT=443
dc config -q
dc config --format json | python3 -c '
import json,sys
config=json.load(sys.stdin)
assert config["networks"]["private"]["internal"]
for name,service in config["services"].items():
    assert service["pull_policy"]=="never"
    if name!="nginx":
        assert not service.get("ports") and list(service["networks"])==["private"]
    else:
        assert [p["target"] for p in service["ports"]]==[443]
json.load(open("config/element/config.json"))
'
verify_images
docker run --pull never --network none -i --rm --entrypoint python matrixdotorg/synapse:v1.167.1 -c '
import sys,yaml
c=yaml.safe_load(sys.stdin)
for key in ("enable_registration","allow_guest_access","url_preview_enabled","report_stats"):
    assert c[key] is False
assert c["trusted_key_servers"]==c["federation_domain_whitelist"]==[]
assert c["max_upload_size"]=="50M"
' <config/synapse/homeserver.yaml
