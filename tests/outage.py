"""Drive two authenticated Matrix clients from the isolated Docker network."""
import http.client
import json
from pathlib import Path
import secrets
import socket
import ssl
import sys
from urllib.parse import quote

MATRIX = "matrix.outage.test"
WEB = "chat.outage.test"
API = "/_matrix/client/v3"
INPUT = json.loads(Path("/tmp/outage-input.json").read_text())
TLS = ssl.create_default_context(cadata=INPUT["ca.pem"])
STATE = Path("/tmp/outage-results.json")


def request(path, *, host=MATRIX, method="GET", body=None, token=None, status=200,
            raw=False):
    headers = {}
    if isinstance(body, dict):
        body = json.dumps(body).encode()
        headers["Content-Type"] = "application/json"
    elif body is not None:
        headers["Content-Type"] = "application/octet-stream"
    if token:
        headers["Authorization"] = "Bearer " + token
    conn = http.client.HTTPSConnection(host, context=TLS, timeout=30)
    conn.sock = TLS.wrap_socket(socket.create_connection(("nginx", 443), timeout=10),
                                server_hostname=host)
    try:
        conn.request(method, path, body, headers)
        response = conn.getresponse()
        payload = response.read()
        assert response.status == status, (path, response.status, status)
        return payload if raw else json.loads(payload)
    finally:
        conn.close()


def send_and_receive(room, sender, recipient):
    sync = request(API + "/sync?timeout=0", token=recipient)["next_batch"]
    message = "offline " + secrets.token_hex(12)
    event = request(f"{API}/rooms/{room}/send/m.room.message/{secrets.token_hex(8)}",
                    method="PUT", body={"msgtype": "m.text", "body": message},
                    token=sender)["event_id"]
    for _ in range(8):
        response = request(f"{API}/sync?timeout=3000&since={quote(sync, safe='')}",
                           token=recipient)
        sync = response["next_batch"]
        joined = response.get("rooms", {}).get("join", {}).get(room, {})
        for received in joined.get("timeline", {}).get("events", []):
            if received["event_id"] == event:
                assert received["content"]["body"] == message
                return event, message
    raise AssertionError("Message was not delivered by sync")


assert not any(line.split()[1] == "00000000"
               for line in Path("/proc/net/route").read_text().splitlines()[1:])
assert b"<title>Element</title>" in request("/", host=WEB, raw=True)
for endpoint in ("/_synapse/admin/v1/server_version", "/_matrix/federation/v1/version"):
    request(endpoint, status=404, raw=True)
request("/_matrix/client/unstable/org.matrix.simplified_msc3575/sync", method="POST",
        body={}, status=401, raw=True)
alice, bob = [request(API + "/login", method="POST", body={
    "type": "m.login.password", "identifier": {"type": "m.id.user", "user": user},
    "password": INPUT[user + ".password"].strip(),
})["access_token"] for user in ("alice", "bob")]
if sys.argv[1] == "before":
    room = request(API + "/createRoom", method="POST", body={"preset": "private_chat"},
                   token=alice)["room_id"]
    request(f"{API}/rooms/{room}/invite", method="POST",
            body={"user_id": "@bob:" + MATRIX}, token=alice)
    assert room in request(API + "/sync?timeout=0", token=bob)["rooms"]["invite"]
    request(f"{API}/rooms/{room}/join", method="POST", body={}, token=bob)
    payload = secrets.token_hex(32)
    uri = request("/_matrix/media/v3/upload", method="POST", body=payload.encode(),
                  token=alice)["content_uri"]
    event, message = send_and_receive(room, alice, bob)
    STATE.write_text(json.dumps({"room": room, "uri": uri, "payload": payload,
                                 "event": event, "message": message}))
else:
    assert sys.argv[1] == "after"
    saved = json.loads(STATE.read_text())
    room, uri, payload = (saved[key] for key in ("room", "uri", "payload"))
    retained = request(f"{API}/rooms/{room}/event/{saved['event']}", token=bob)
    assert retained["content"]["body"] == saved["message"]
assert request("/_matrix/client/v1/media/download/" + uri.removeprefix("mxc://"),
               token=bob, raw=True) == payload.encode()
send_and_receive(room, alice, bob)
send_and_receive(room, bob, alice)
print(f"Isolated Matrix transactions passed ({sys.argv[1]})")
