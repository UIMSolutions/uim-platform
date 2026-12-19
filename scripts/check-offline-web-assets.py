#!/usr/bin/env python3
"""Validate complete pinned web assets in a clean checkout."""
import hashlib
from pathlib import Path
root = Path(__file__).resolve().parents[1]
blobs = {
  "tabler.min.css": "1f832077e09b6ed962624c20743a2d867605577f",
  "tabler.min.js": "b9831124dd7f305e586768be966b1e7fb76c0c6c",
  "htmx.min.js": "59937d712d905c314d0bbcd3c49cc8a15d0b6cdd",
  "tabler-icons.min.css": "360c679c329dcdcf409fa0a70cae0336ae4562d7",
  "tabler-icons.woff2": "a0dbff5aef071818ac733d8beb19d7ccad5e9c94",
  "LICENSE.tabler": "dd5cf8a5c0fa5305ba2b5b0e8da833e1cb6ebd26",
  "LICENSE.htmx": "d3061a372fda562b5a1d0a85bc56c67fc0d7d3fb",
  "LICENSE.tabler-icons": "974db1ac4bf441b79b9d7004206ce934f934d5e0"
}
for base in ["malware-scanning", "integration-suite"]:
    backend = root / base / "backend"
    for name, sha in blobs.items():
        data = (backend / "public" / "vendor" / name).read_bytes()
        assert hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest() == sha, (base, name)
    for template in (backend / "views").rglob("*.dt"):
        body = template.read_text(encoding="utf-8")
        assert not any(cdn in body for cdn in ("cdn.jsdelivr.net/npm/@tabler/", "cdn.jsdelivr.net/npm/htmx.org", "unpkg.com/htmx.org")), template
    assert (backend / "public/vendor/tabler-icons.woff2").read_bytes().startswith(b"wOF2")
    assert '"public"' in (backend / "dub.sdl").read_text(), base
print("Offline UI assets verified")

# Optional runtime test against an already-running server; fail on redirects or
# missing/corrupt assets, and compare the actual bytes to the checked-in blobs.
import argparse
import urllib.request
from urllib.parse import urlsplit
parser = argparse.ArgumentParser(description=__doc__)
parser.add_argument("--base-url", help="loopback console base, e.g. http://127.0.0.1:18140/ui")
args = parser.parse_args()
if args.base_url:
    base = args.base_url.rstrip("/")
    parsed = urlsplit(base)
    assert parsed.scheme == "http" and parsed.hostname in ("127.0.0.1", "localhost", "::1"), base
    opener = urllib.request.build_opener(urllib.request.ProxyHandler({}))
    for name, sha in blobs.items():
        url = base + "/assets/" + name
        with opener.open(url, timeout=10) as response:
            assert response.status == 200 and response.url == url, url
            data = response.read()
            assert hashlib.sha1(b"blob " + str(len(data)).encode() + b"\0" + data).hexdigest() == sha, name
            if name.endswith(".woff2"):
                assert response.headers.get_content_type() == "font/woff2", name
    with opener.open(base + "/", timeout=10) as response:
        assert response.url.startswith(base + "/"), response.url
        html = response.read().decode("utf-8")
        assert "cdn.jsdelivr.net" not in html and "unpkg.com" not in html
        assert "/assets/tabler.min.css" in html
    print("Runtime HTTP assets verified")
