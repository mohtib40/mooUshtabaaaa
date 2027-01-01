import http.client
import json
import os
import secrets
import socket
import ssl
import subprocess
import sys

host, web, port = (os.environ[k] for k in ("MATRIX", "WEB", "PORT"))
ctx = ssl.create_default_context(cafile=os.getenv("CURL_CA_BUNDLE"))


def request(path, status=200, body=None, domain=host, token=None):
    conn = http.client.HTTPSConnection(domain, int(port), context=ctx, timeout=20)
    conn.sock = ctx.wrap_socket(socket.create_connection(("127.0.0.1", int(port)), 20),
                                server_hostname=domain)
    headers = {"Content-Type": "application/json"}
    if token:
        headers["Authorization"] = "Bearer " + token
    if path == "/limit":
        conn.putrequest("POST", "/_matrix/media/v3/upload")
        conn.putheader("Content-Length", str(50 * 1024**2 + 1))
        conn.endheaders()
    else:
        conn.request("GET" if body is None else "POST", path,
                     None if body is None else json.dumps(body), headers)
    response = conn.getresponse()
    if response.status != status:
        raise RuntimeError((path, response.status, status))
    result = response.read()
    conn.close()
    return json.loads(result) if status == 200 else None


for route in ("/_synapse/admin/v1/server_version", "/_matrix/federation/v1/version",
              "/_matrix/key/v2/server", "/.well-known/matrix/server"):
    request(route, 404)
request("/_matrix/client/v3/register", 403, {})
request("/_matrix/client/v3/register?kind=guest", 403, {})
request("/limit", 413)
discovery = request("/.well-known/matrix/client")
assert discovery["m.homeserver"]["base_url"] == "https://" + host
assert request("/config." + web + ".json", domain=web)["default_server_config"]["m.homeserver"]["base_url"] == discovery["m.homeserver"]["base_url"]
assert "v1.12" in request("/_matrix/client/versions")["versions"]
if sys.argv[1] == "--create-test-user":
    user = "lab" + secrets.token_hex(4)
    password = secrets.token_hex(24)
    subprocess.run(["scripts/create-user.sh", user, "--stdin"], input=password + "\n",
                   text=True, check=True)
    auth = request("/_matrix/client/v3/login", body={
        "type": "m.login.password", "user": user, "password": password})
    token = auth["access_token"]
    assert request("/_matrix/client/v3/account/whoami", token=token)["user_id"] == "@" + user + ":" + host
    assert request("/_matrix/client/v1/media/config", token=token)["m.upload.size"] == 52428800
    payload = {"test": secrets.token_hex(12)}
    media = request("/_matrix/media/v3/upload", body=payload, token=token)["content_uri"]
    assert media.startswith("mxc://" + host + "/")
    assert request("/_matrix/client/v1/media/download/" + media[6:], token=token) == payload
    room = request("/_matrix/client/v3/createRoom", body={"preset": "private_chat"}, token=token)["room_id"]
    encryption = request("/_matrix/client/v3/rooms/" + room + "/state/m.room.encryption", token=token)
    assert encryption["algorithm"] == "m.megolm.v1.aes-sha2"
    request("/_matrix/client/v3/logout", body={}, token=token)
print("HTTPS/API OK")
