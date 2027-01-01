"""Optional Chromium/Playwright acceptance test for a disposable lab.

Use a Chromium profile trust store containing the lab CA. Map both hostnames to
the lab HTTPS port. The two browser contexts start without cookies or storage.
"""
import os
from pathlib import Path

import secrets
from urllib.parse import quote, urlsplit

from playwright.sync_api import expect, sync_playwright

matrix = os.environ["MATRIX"]
web = os.environ["WEB"]
port = int(os.environ["PORT"])
credentials = Path(os.environ["TEST_CREDENTIAL_DIR"])
user_a = os.getenv("TEST_USER_A", "alice")
user_b = os.getenv("TEST_USER_B", "bob")
assert user_a != user_b
run_id = secrets.token_hex(6)
content = f"matrix media {run_id}".encode()
violations = []
external_requests = []


def login(browser, user):
    context = browser.new_context()
    context.add_init_script("""
      window.cspViolations = [];
      document.addEventListener("securitypolicyviolation", event => {
        window.cspViolations.push([event.violatedDirective, event.blockedURI]);
      });
    """)

    def route_request(route):
        host = urlsplit(route.request.url).hostname
        if host not in (matrix, web):
            external_requests.append(host)
            route.abort()
        else:
            route.continue_()

    context.route("http*://**/*", route_request)
    page = context.new_page()
    password = (credentials / f"{user}.password").read_text().strip()
    page.goto(f"https://{web}/")
    page.get_by_role("textbox", name="Username").fill(user)
    page.get_by_label("Password", exact=True).fill(password)
    with page.expect_response(lambda r: urlsplit(r.url).path.endswith("/sync") and r.ok,
                              timeout=45000):
        with page.expect_response(lambda r: r.url.endswith("/login")
                                  and r.request.method == "POST") as login_response:
            page.get_by_role("button", name="Sign in", exact=True).click()
        response = login_response.value
        assert response.ok, ("login", response.status)
        auth = response.json()
    return page, auth["access_token"]


def matrix_api(page, token, path, body):
    return page.evaluate("""async ({url, token, body}) => {
      const response = await fetch(url, {
        method: "POST", headers: {"Authorization": "Bearer " + token,
        "Content-Type": "application/json"}, body: JSON.stringify(body)
      });
      if (!response.ok) throw Error("Matrix request returned " + response.status);
      return response.json();
    }""", {"url": f"https://{matrix}/_matrix/client/v3{path}",
            "token": token, "body": body})


def send(page, message):
    composer = page.locator('[contenteditable="true"][role="textbox"]').last
    expect(composer).to_be_visible(timeout=30000)
    with page.expect_response(
        lambda r: r.request.method == "PUT" and "/send/m.room.encrypted/" in r.url,
        timeout=30000,
    ) as encrypted:
        composer.fill(message)
        composer.press("Enter")
    response = encrypted.value
    assert response.ok
    wire_event = response.request.post_data_json
    assert wire_event["algorithm"] == "m.megolm.v1.aes-sha2"
    assert wire_event["ciphertext"] and message not in response.request.post_data


with sync_playwright() as playwright:
    browser = playwright.chromium.launch(
        executable_path=os.environ.get("CHROMIUM", "/usr/bin/chromium"),
        args=["--no-proxy-server", "--disable-background-networking",
              f"--host-resolver-rules=MAP {matrix} 127.0.0.1:{port}, "
              f"MAP {web} 127.0.0.1:{port}, MAP * ~NOTFOUND"],
    )
    alice, alice_token = login(browser, user_a)
    bob, _ = login(browser, user_b)
    room_name = f"Review {run_id}"
    room = matrix_api(alice, alice_token, "/createRoom", {
        "name": room_name, "preset": "private_chat",
        "initial_state": [{"type": "m.room.encryption", "state_key": "",
                           "content": {"algorithm": "m.megolm.v1.aes-sha2"}}],
        "invite": [f"@{user_b}:{matrix}"],
    })["room_id"]
    for page in (alice, bob):
        page.evaluate("(room) => { location.hash = room; }", f"/room/{quote(room, safe='!:')}")
    bob.get_by_role("button", name="Accept", exact=True).click(timeout=30000)
    for sender, recipient, name in ((alice, bob, "alice"), (bob, alice, "bob")):
        message = f"encrypted {name} {run_id}"
        send(sender, message)
        expect(recipient.get_by_text(message, exact=True)).to_be_visible(timeout=30000)

    filename = f"{run_id[:8]}.txt"
    with alice.expect_file_chooser() as chooser:
        alice.get_by_role("button", name="Attachment", exact=True).click()
    chooser.value.set_files({
        "name": filename, "mimeType": "text/plain", "buffer": content,
    })
    upload = alice.get_by_role("button", name="Upload", exact=True)
    upload.click(timeout=15000)
    tile = bob.get_by_role("listitem").filter(has_text=filename).last
    attachment = tile.get_by_role("button", name="Download", exact=True)
    expect(attachment).to_be_visible(timeout=30000)
    with bob.expect_download(timeout=30000) as download:
        attachment.click()
    assert download.value.path().read_bytes() == content
    for page in (alice, bob):
        violations.extend(page.evaluate("window.cspViolations"))
    assert not violations, violations
    assert not external_requests, external_requests
    print("Element Web login, bidirectional Megolm decryption and media download OK")
