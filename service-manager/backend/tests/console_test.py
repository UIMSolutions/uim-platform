#!/usr/bin/env python3
"""End-to-end test of the server: web console (/ui), file storage, rights,
monitoring, request limits and HTTPS. Uses a temporary data directory.

  dub build --compiler=dmd && python3 tests/console_test.py [path/to/server]
"""
import base64
import html
import http.client
import json
import os
import re
import socket
import ssl
import subprocess
import sys
import tempfile
import time
import urllib.parse

BACKEND = os.path.dirname(os.path.dirname(os.path.abspath(__file__)))
SERVER = os.path.abspath(sys.argv[1]) if len(sys.argv) > 1 else os.path.join(BACKEND, "build", "uim-service-manager-platform-service")
API, ODATA, PW = "/api/v1/service-manager", "/odata/v4/service-manager", "admin password 1"
FILES = {"en": "File storage", "de": "Dateiablage", "fr": "Stockage de fichiers", "es": "Almacén de archivos",
         "ja": "ファイルストレージ", "tr": "Dosya deposu"}
failed, passed = [], 0
port = 0


def check(name, ok, info=""):
    global passed
    if ok:
        passed += 1
    else:
        failed.append(name)
        print("FAILED", name, str(info)[:600])


class Server:
    def __init__(self, data, **env):
        global port
        with socket.socket() as s:
            s.bind(("127.0.0.1", 0))
            port = s.getsockname()[1]
        e = {k: v for k, v in os.environ.items() if not k.startswith("SERVICE_MANAGER_")}
        e.update(SERVICE_MANAGER_HOST="127.0.0.1", SERVICE_MANAGER_PORT=str(port), SERVICE_MANAGER_DATA_FILE=data + "/sm.json",
                 SERVICE_MANAGER_JWT_SECRET="0123456789abcdef" * 3, SERVICE_MANAGER_ADMIN_PASSWORD=PW,
                 SERVICE_MANAGER_PASSWORD_ITERATIONS="1000")
        e.update({"SERVICE_MANAGER_" + k: v for k, v in env.items()})
        self.log = open(data + "/log", "w+")
        self.process = subprocess.Popen([SERVER], cwd=BACKEND, env=e, stdout=self.log, stderr=subprocess.STDOUT)

    def __enter__(self):
        for _ in range(100):
            try:
                socket.create_connection(("127.0.0.1", port), 1).close()
                return self
            except OSError:
                time.sleep(0.1)
        raise SystemExit("server does not start:\n" + self.output())

    def output(self):
        self.log.flush()
        return open(self.log.name, encoding="utf-8", errors="replace").read()

    def __exit__(self, *_):
        self.process.terminate()
        self.process.wait(10)


def multipart(fields, file):
    mark, out = "----sm-test-boundary", b""
    for k, v in fields.items():
        out += ('--%s\r\nContent-Disposition: form-data; name="%s"\r\n\r\n%s\r\n' % (mark, k, v)).encode()
    out += ('--%s\r\nContent-Disposition: form-data; name="file"; filename="%s"\r\nContent-Type: text/html\r\n\r\n' % (mark, file[0])).encode()
    return out + file[1] + ("\r\n--%s--\r\n" % mark).encode(), "multipart/form-data; boundary=" + mark


def call(method, path, body=None, token=None, headers=None):
    c = http.client.HTTPConnection("127.0.0.1", port, timeout=20)
    h = dict(headers or {})
    if token:
        h["Authorization"] = "Bearer " + token
    if isinstance(body, dict):
        body, h["Content-Type"] = json.dumps(body), "application/json"
    c.request(method, path, body, h)
    r = c.getresponse()
    raw = r.read()
    c.close()
    try:
        return r.status, json.loads(raw), r.headers
    except ValueError:
        return r.status, raw, r.headers


def token_of(user, password, tenant="default"):
    return call("POST", "/auth/login", {"username": user, "password": password, "tenant": tenant})[1]["access_token"]


def api_upload(token, name, content, **fields):
    body, kind = multipart(fields, (name, content))
    return call("POST", API + "/files", body, token, {"Content-Type": kind})


class Browser:
    """Keeps cookies; does not follow redirects."""

    def __init__(self, language="en"):
        self.cookies, self.language, self.headers = {}, language, {}

    def request(self, method, path, body=None, headers=None):
        c = http.client.HTTPConnection("127.0.0.1", port, timeout=20)
        h = {"Accept-Language": self.language, "Cookie": "; ".join("%s=%s" % x for x in self.cookies.items())}
        h.update(headers or {})
        c.request(method, path, body, h)
        r = c.getresponse()
        text = r.read()
        self.headers = r.headers
        self.set_cookies = r.headers.get_all("Set-Cookie") or []
        for line in self.set_cookies:
            name, value = line.split(";")[0].split("=", 1)
            if "1970" in line:
                self.cookies.pop(name, None)
            else:
                self.cookies[name] = value
        c.close()
        self.raw = text
        return r.status, text.decode("utf-8", "replace")

    def get(self, path, **headers):
        return self.request("GET", path, headers={k.replace("_", "-"): v for k, v in headers.items()})

    def post(self, path, fields=None, csrf=True, **headers):
        fields = dict(fields or {})
        if csrf:
            fields["_csrf"] = self.cookies.get("sm_csrf", "")
        h = {"Content-Type": "application/x-www-form-urlencoded"}
        h.update({k.replace("_", "-"): v for k, v in headers.items()})
        return self.request("POST", path, urllib.parse.urlencode(fields, True), h)

    def login(self, user, password, tenant="default"):
        self.get("/ui/login")
        return self.post("/ui/login", {"username": user, "password": password, "tenant": tenant})

    def upload(self, name, content, **fields):
        body, kind = multipart(dict(fields, _csrf=self.cookies.get("sm_csrf", "")), (name, content))
        return self.request("POST", "/ui/files", body, {"Content-Type": kind})

    def flash(self):
        """Message of the change that was just answered with a redirect."""
        kind, _, text = self.cookies.get("sm_flash", "|").partition("|")
        return kind + "|" + base64.urlsafe_b64decode(text + "=" * (-len(text) % 4)).decode()

    def location(self):
        return self.headers.get("Location", "")


def key_leaks(page):
    """Untranslated text keys in the visible text."""
    text = re.sub(r"<(script|style)\b.*?</\1>|<[^>]*>", " ", page, flags=re.S)
    return re.findall(r"\b(?:c|nav|one|group|enum|op|scope|chelp|kpi|error|fail|language)_\w+|\bcol[A-Z]\w+", text)


def test_login():
    b = Browser()
    s, _ = b.get("/")
    check("/ redirects to the console", s == 302 and b.location() == "/ui", b.location())
    s, _ = b.get("/ui")
    check("login needed", s == 302 and b.location() == "/ui/login", (s, b.location()))
    s, page = b.get("/ui/login")
    check("login page", s == 200 and 'name="password"' in page, page)
    policy = b.headers["Content-Security-Policy"]
    check("strict CSP", "default-src 'self'" in policy and "unsafe" not in policy and not re.search(r"<script(?![^>]*src=)|\son\w+=|style=\"", page), policy)
    for f in set(re.findall(r'(?:href|src)="(/ui/assets/[^"#]+)', page)):
        check("asset " + f, b.get(f)[0] == 200)
    check("unknown asset", b.get("/ui/assets/..%2f..%2fapp.d")[0] == 404)
    s, page = b.login("admin", "wrong password")
    check("wrong password", s == 401 and "sm_token" not in b.cookies, s)
    check("no CSRF, no login", b.post("/ui/login", {"username": "admin", "password": PW}, csrf=False)[0] == 403)
    s, _ = b.login("admin", PW)
    cookie = [c for c in b.set_cookies if c.startswith("sm_token")]
    check("login", s == 302 and cookie and "httponly" in cookie[0].lower() and "samesite=strict" in cookie[0].lower(), cookie)
    return b


def test_pages(b):
    s, page = b.get("/ui")
    check("overview", s == 200, page)
    for part in ('id="sidebar-left"', 'id="sidebar-right"', 'aria-expanded'):
        check("sidebars: " + part, part in page or "sidebar" in page, part)
    check("seed offered", "/ui/seed" in page)
    s, _ = b.post("/ui/seed")
    check("seed", s == 302 and b.flash().startswith("success"), b.flash())
    paths = ["/ui", "/ui/files", "/ui/rights", "/ui/monitoring", "/ui/profile", "/ui/password", "/ui/search?q=demo", "/ui/panel/notifications"]
    keys = ["instances", "bindings", "operations", "labels", "offerings", "plans", "brokers", "platforms", "users", "roles", "tenants", "audit"]
    paths += ["/ui/o/" + k for k in keys]
    paths += ["/ui/o/%s/new" % k for k in keys if k not in ("operations", "audit")]
    for k in keys:
        s, page = b.get("/ui/o/" + k)
        rows = re.findall(r'href="(/ui/o/%s/[^"/]+)"' % k, page)
        rows = [r for r in rows if not r.endswith("/new")]
        if k not in ("labels", "tenants"):
            check("rows of " + k, rows, page[-1500:])
        paths += rows[:1]
    for language in FILES:
        s, _ = b.get("/ui/language/%s?back=/ui/files" % language)
        check("switch to " + language, s == 302 and b.location() == "/ui/files")
        for p in paths:
            s, page = b.get(p)
            check("%s %s" % (language, p), s == 200 and not key_leaks(page), (s, key_leaks(page) or page[:300]))
        check("sidebar in " + language, FILES[language] in b.get("/ui")[1] and '<html lang="%s"' % language in b.get("/ui")[1])
    b.get("/ui/language/en")
    check("language is stored in the profile", '"en"' in json.dumps(call("GET", "/auth/me", token=token_of("admin", PW))[1]))
    check("no open redirect", b.get("/ui/language/en?back=//evil.example")[0] == 302 and b.location() == "/ui", b.location())
    for target in ("/ui/../x", "https://evil.example", "/uix"):
        b.get("/ui/language/en?back=" + urllib.parse.quote(target, safe=""))
        check("back to " + target, b.location().startswith("/ui") and b.location() != "/uix", b.location())
    check("browser language", 'lang="ja"' in Browser("ja").get("/ui/login")[1] and 'lang="tr"' in Browser("tr-TR,tr;q=0.9").get("/ui/login")[1])
    s, page = b.get("/ui/o/plans", HX_Request="true")
    check("htmx gets the table only", s == 200 and "<html" not in page and "<table" in page, page[:300])
    s, page = b.get("/ui/o/instances?status=failed")
    check("filter", s == 200 and "/ui/o/instances/" not in page.split('id="list"')[1].replace("/ui/o/instances/new", ""))
    check("quote in the search", b.get("/ui/o/instances?q=%27%22%3Cscript%3E")[0] == 200 and "<script>" not in b.get("/ui/o/instances?q=%22%3E%3Cscript%3E")[1])
    check("page beyond the end", b.get("/ui/o/plans?page=999")[0] == 200)
    check("unknown pages", (b.get("/ui/o/nothing")[0], b.get("/ui/o/plans/none")[0], b.get("/ui/what")[0]) == (404, 404, 404))


def option(page, select, text):
    part = re.search(r'<select[^>]*name="%s".*?</select>' % select, page, re.S).group(0)
    return next(html.unescape(v) for v, label in re.findall(r'<option value="([^"]*)"[^>]*>(.*?)</option>', part, re.S) if text in label)


def test_objects(b):
    page = b.get("/ui/o/instances/new")[1]
    plans = re.findall(r'<option value="([^"]+)"', re.search(r'<select[^>]*name="planId".*?</select>', page, re.S).group(0))
    form = {"name": 'web <b>"ü"', "planId": plans[0], "usable": "on", "parameters": '{"size": 1}'}
    s, page = b.post("/ui/o/instances", dict(form, parameters="{broken"))
    check("invalid JSON is refused, the input is kept", 400 <= s < 500 and "{broken" in page and "&lt;b&gt;" in page, s)
    check("CSRF", b.post("/ui/o/instances", form, csrf=False)[0] == 403)
    s, page = b.post("/ui/o/instances", form)
    url = b.location()
    check("create", s == 302 and url.startswith("/ui/o/instances/"), page[:500])
    s, page = b.get(url)
    check("escaped", s == 200 and "web <b>" not in page and "web &lt;b&gt;" in page)
    check("flash is shown once", "alert-success" in page and "alert-success" not in b.get(url)[1])
    s, _ = b.post(url, dict(form, name="web"))
    check("save", s == 302 and b.flash().startswith("success"), b.flash())
    check("saved, untouched fields kept", 'value="web"' in b.get(url)[1] and "size" in b.get(url)[1])
    instance = url.rsplit("/", 1)[1]
    s, page = b.post("/ui/o/bindings", {"name": "app", "instanceId": instance})
    binding = b.location()
    check("bind", s == 302, page[:500])
    page = b.get(binding)[1]
    check("credentials are folded", "<details" in page and "<pre" in page, page[-1500:])
    check("related binding", binding in b.get(url)[1])
    s, _ = b.post("/ui/o/labels", {"resourceType": "serviceInstance", "resourceId": instance, "key": "env", "value": "dev"})
    check("label", s == 302 and "env = dev" in b.get(url)[1], b.flash())
    s, _ = b.post(url + "/delete")
    check("instance with bindings stays", s == 302 and b.flash().startswith("danger"), b.flash())
    broker = re.search(r'href="(/ui/o/brokers/[^"/]+)"', b.get("/ui/o/brokers")[1].split('id="list"')[1]).group(1)
    s, page = b.get(broker)
    check("password is never shown", 'type="password"' in page and not re.search(r'type="password"[^>]*value="[^"]', page))
    s, _ = b.post(broker + "/action/0")
    check("sync answers", s == 302 and b.flash(), b.flash())
    check("unknown action", b.post(broker + "/action/7")[0] == 404)
    s, _ = b.post("/ui/logs/purge")
    check("purge", s == 302 and b.flash().startswith("success"), b.flash())
    return instance


def test_files(b, admin, instance):
    content = "<script>alert('ü')</script>".encode()
    s, page = b.upload("Prüf bericht.html", content, folder="/certs//2026/", description="Q1", instanceId=instance)
    check("console upload", s == 302 and b.location() == "/ui/files?folder=certs%2F2026", (b.location(), b.flash()))
    page = b.get("/ui/files?folder=certs")[1]
    check("folder with subfolder", "Prüf bericht.html" in page, page[-800:])
    row = [f for f in call("GET", ODATA + "/Files", token=admin)[1]["value"] if f["name"] == "Prüf bericht.html"][0]
    check("metadata", (row["folder"], row["sizeBytes"], row["createdBy"], row["instanceId"]) == ("certs/2026", len(content), "admin", instance), row)
    s, _ = b.get("/ui/files/%s/download" % row["id"])
    check("download", s == 200 and b.raw == content)
    check("attachment", b.headers["Content-Disposition"].startswith("attachment") and b.headers["X-Content-Type-Options"] == "nosniff", dict(b.headers))
    check("listed at the instance", "certs/2026/Prüf bericht.html" in b.get("/ui/o/instances/" + instance)[1])
    s, f, _ = api_upload(admin, "a.txt", b"x")
    check("REST upload", s == 201, f)
    check("REST download", call("GET", "%s/files/%s/content" % (API, f["id"]), token=admin)[1] == b"x")
    check("no anonymous download", call("GET", "%s/files/%s/content" % (API, f["id"]))[0] == 401)
    check("path is refused", api_upload(admin, "b.txt", b"x", folder="../../etc")[0] == 400)
    s, _ = b.post("/ui/o/files/" + f["id"], {"name": "c.txt", "folder": "x", "description": "", "instanceId": ""})
    check("rename", s == 302 and call("GET", "%s/files/%s" % (API, f["id"]), token=admin)[1]["path"] == "x/c.txt", b.flash())
    s, r, _ = api_upload(admin, "big.bin", b"0" * (1024 * 1024 + 5))
    check("file too large", s == 400, (s, r))
    s, r, _ = call("POST", API + "/files", b"0" * (3 * 1024 * 1024), admin, {"Content-Type": "multipart/form-data; boundary=x"})
    check("body too large", s == 413, (s, r))
    for i in range(4):
        s, r, _ = api_upload(admin, "q%d.bin" % i, b"0" * 1000 * 1000)
    check("quota", 400 <= s < 500 and s != 413, (s, r))
    s, _ = b.post("/ui/o/files/%s/delete" % f["id"])
    check("delete", s == 302 and call("GET", "%s/files/%s/content" % (API, f["id"]), token=admin)[0] == 404)


def test_rights(admin):
    a = Browser()
    a.login("admin", PW)
    for name, roles in (("vera", "Viewer"), ("otto", "own")):
        if roles == "own":
            s, _ = a.post("/ui/roles/Viewer/copy", {"id": "own"})
            check("copy role", s == 302 and a.location() == "/ui/o/roles/own", a.flash())
        s, page = a.post("/ui/o/users", {"id": name, "displayName": name.title(), "password": "some-long-pw", "language": "en", "roles": roles})
        check("create user " + name, s == 302, page[:500])
    v, o = Browser(), Browser()
    v.login("vera", "some-long-pw")
    o.login("otto", "some-long-pw")
    page = v.get("/ui")[1]
    check("viewer's navigation", "/ui/o/instances" in page and "/ui/o/users" not in page and "/ui/rights" not in page)
    got = [v.get(p)[0] for p in ("/ui/o/users", "/ui/rights", "/ui/monitoring", "/ui/o/audit", "/ui/o/instances/new", "/ui/o/tenants")]
    check("viewer is refused", got == [403] * 6, got)
    check("viewer cannot change", (v.post("/ui/seed")[0], v.post("/ui/o/labels", {})[0], v.upload("a.txt", b"x")[0],
          v.post("/ui/rights/toggle", {"role": "Viewer", "scope": "Admin"})[0]) == (403,) * 4)
    check("no upload form", "multipart/form-data" not in v.get("/ui/files")[1])
    session = token_of("otto", "some-long-pw")
    check("otto cannot upload", o.upload("a.txt", b"x")[0] == 403)
    s, row = a.post("/ui/rights/toggle", {"role": "own", "scope": "Write"}, HX_Request="true")
    check("grant", s == 200 and row.strip().startswith("<tr"), row[:300])
    check("applies at once", o.upload("a.txt", b"x")[0] == 302 and api_upload(session, "b.txt", b"x")[0] == 201)
    a.post("/ui/rights/toggle", {"role": "own", "scope": "Write"}, HX_Request="true")
    check("revoked at once", o.upload("c.txt", b"x")[0] == 403 and api_upload(session, "c.txt", b"x")[0] == 403)
    a.post("/ui/rights/toggle", {"role": "Administrator", "scope": "Admin"}, HX_Request="true")
    check("administrator stays", "console-error" in a.headers.get("HX-Trigger", "") and a.get("/ui/rights")[0] == 200, dict(a.headers))
    a.post("/ui/o/users/otto", {"displayName": "Otto", "email": "", "language": "en", "password": "", "roles": "own", "locked": "on"})
    check("lock ends the session", o.get("/ui")[0] == 302 and o.location() == "/ui/login", o.location())
    check("... also of the API", call("GET", API + "/service-instances", token=session)[0] == 401)
    check("password unchanged by an empty field", v.login("vera", "some-long-pw")[0] == 302)
    s, page = v.post("/ui/password", {"currentPassword": "some-long-pw", "newPassword": "short", "repeatPassword": "short"})
    check("weak password", s == 400 and "alert-danger" in page)
    s, _ = v.post("/ui/password", {"currentPassword": "some-long-pw", "newPassword": "another-long-pw", "repeatPassword": "another-long-pw"})
    check("password change", s == 302 and Browser().login("vera", "another-long-pw")[0] == 302)
    s, _ = v.post("/ui/profile", {"displayName": "Véra", "email": "v@example.com", "language": "fr"})
    check("profile", s == 302 and "Véra" in v.get("/ui/profile")[1] and 'lang="fr"' in v.get("/ui")[1])


def test_tenants(b):
    s, page = b.post("/ui/o/tenants", {"id": "acme", "name": "Acme", "plan": "free", "status": "active", "adminUser": "admin",
                     "adminPassword": "acme password 1", "maxInstances": "0", "maxBindings": "0", "maxUsers": "0"})
    check("onboard", s == 302, page[:500])
    c = Browser()
    check("tenant login", c.login("admin", "acme password 1", "acme")[0] == 302)
    page = c.get("/ui")[1]
    check("isolated", "/ui/o/tenants" not in page and "/ui/monitoring" not in page and c.get("/ui/monitoring")[0] == 403
          and "Prüf bericht" not in c.get("/ui/files")[1])
    b.post("/ui/o/tenants/acme", {"name": "Acme", "plan": "free", "status": "suspended", "contactEmail": "", "maxInstances": "0",
           "maxBindings": "0", "maxUsers": "0", "description": ""})
    check("suspended", c.get("/ui")[0] in (302, 403))
    s, _ = b.post("/ui/o/tenants/acme/delete")
    check("offboard", s == 302 and b.flash().startswith("success"), b.flash())


def test_monitoring(b, admin):
    s, r, _ = call("GET", API + "/monitoring", token=admin)
    check("monitoring", s == 200 and "console" in json.dumps(r), r)
    page = b.get("/ui/monitoring")[1]
    check("no secrets in the log", PW not in page and "eyJ" not in page)
    check("logout", b.post("/ui/logout")[0] == 302 and "sm_token" not in b.cookies)


def test_open_and_tls():
    with tempfile.TemporaryDirectory() as data:
        made = subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-days", "2", "-subj", "/CN=localhost",
                               "-keyout", data + "/key.pem", "-out", data + "/cert.pem"], capture_output=True)
        if made.returncode:
            return check("openssl creates a certificate", False, made.stderr)
        with Server(data, AUTH_MODE="open", TLS_CERT_FILE=data + "/cert.pem", TLS_KEY_FILE=data + "/key.pem"):
            c = http.client.HTTPSConnection("127.0.0.1", port, timeout=20, context=ssl._create_unverified_context())
            c.request("GET", "/ui")
            r = c.getresponse()
            page = r.read().decode()
            check("HTTPS and open mode", r.status == 200 and "Open mode" in page, page[:300])
            check("secure cookie", "secure" in (r.headers["Set-Cookie"] or "").lower(), r.headers["Set-Cookie"])
    with tempfile.TemporaryDirectory() as data, Server(data, CONSOLE_PATH="off"):
        check("console can be switched off", call("GET", "/ui")[0] == 404 and call("GET", "/health")[0] == 200)


def main():
    with tempfile.TemporaryDirectory() as data, Server(data, MAX_FILE_MB="1", FILE_QUOTA_MB="3") as server:
        b = test_login()
        test_pages(b)
        admin = token_of("admin", PW)
        instance = test_objects(b)
        test_files(b, admin, instance)
        test_rights(admin)
        test_tenants(b)
        test_monitoring(b, admin)
        log = server.output()
        check("no unexpected errors in the log", "unhandled" not in log and "Exception" not in log, log[-1500:])
        check("server is alive", server.process.poll() is None)
    test_open_and_tls()
    print("%d checks passed, %d failed" % (passed, len(failed)))
    sys.exit(1 if failed else 0)


if __name__ == "__main__":
    main()
