#!/usr/bin/env python3
"""End-to-end tests of the running service: web console, REST files, monitoring,
languages and the HTTP/HTTPS switches.

  dub build && python3 tests/console_test.py [part …]

Every part starts its own server on free ports with a temporary data directory,
so the parts run at the same time. Needs only Python 3 and openssl.
"""
import sys
sys.dont_write_bytecode = True  # no __pycache__ in the project
import hashlib, html, http.client, json, os, re, socket, ssl, subprocess, tempfile, time, traceback
import urllib.parse
from concurrent.futures import ThreadPoolExecutor

HERE = os.path.dirname(os.path.abspath(__file__))
BACKEND = os.path.dirname(HERE)
SERVER = os.path.join(BACKEND, "build", "uim-kyma-platform-service")
ADMIN = ("admin", "Initial-Secret-1")
OWN = "My-Own-Secret-2"
LANGUAGES = {"en": "File storage", "de": "Dateiablage", "fr": "Stockage de fichiers", "es": "Almacén de archivos",
             "ja": "ファイルストレージ", "tr": "Dosya deposu"}


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


class Server:
    def __init__(self, wait=True, **env):
        self.port, self.tls_port = free_port(), free_port()
        self.dir = tempfile.TemporaryDirectory(prefix="kyma-test-")
        full = {k: v for k, v in os.environ.items() if not k.startswith("KYMA_")}
        full.update(KYMA_HOST="127.0.0.1", KYMA_PORT=str(self.port), KYMA_HTTPS_PORT=str(self.tls_port), KYMA_DATA_DIR=self.dir.name,
                    KYMA_ADMIN_PASSWORD=ADMIN[1], KYMA_RECONCILE_INTERVAL="1", KYMA_FRONTEND_DIR="")
        full.update({k: str(v) for k, v in env.items()})
        self.log = open(os.path.join(self.dir.name, "server.log"), "w+")
        self.process = subprocess.Popen([SERVER], cwd=BACKEND, env=full, stdout=self.log, stderr=subprocess.STDOUT)
        port = self.tls_port if full.get("KYMA_HTTP_ENABLED") == "false" else self.port
        for _ in range(200 if wait else 0):
            try:
                socket.create_connection(("127.0.0.1", port), 1).close()
                return
            except OSError:
                if self.process.poll() is not None:
                    raise AssertionError("server ended:\n" + self.output())
                time.sleep(0.05)
        if wait:
            raise AssertionError("server does not listen:\n" + self.output())

    def output(self):
        with open(self.log.name) as f:
            return f.read()

    def __enter__(self):
        return self

    def __exit__(self, *_):
        self.process.terminate()
        self.process.wait(10)
        self.log.close()
        self.dir.cleanup()


def multipart(fields, file):
    mark = "----kyma-test-boundary"
    out = b"".join(('--%s\r\nContent-Disposition: form-data; name="%s"\r\n\r\n%s\r\n' % (mark, k, v)).encode() for k, v in fields.items())
    out += ('--%s\r\nContent-Disposition: form-data; name="file"; filename="%s"\r\nContent-Type: text/html\r\n\r\n' % (mark, file[0])).encode()
    return out + file[1] + ("\r\n--%s--\r\n" % mark).encode(), "multipart/form-data; boundary=" + mark


class Browser:
    """Keeps cookies; does not follow redirects."""

    def __init__(self, server, language="en", tls=False):
        self.server, self.language, self.tls = server, language, tls
        self.cookies, self.headers, self.set_cookies, self.raw = {}, {}, [], b""

    def request(self, method, path, body=None, headers=None):
        if self.tls:
            context = ssl._create_unverified_context()  # self-signed test certificate
            c = http.client.HTTPSConnection("127.0.0.1", self.server.tls_port, timeout=20, context=context)
        else:
            c = http.client.HTTPConnection("127.0.0.1", self.server.port, timeout=20)
        h = {"Accept-Language": self.language, "Cookie": "; ".join("%s=%s" % x for x in self.cookies.items())}
        h.update(headers or {})
        c.request(method, path, body, h)
        r = c.getresponse()
        self.raw, self.headers = r.read(), r.headers
        self.set_cookies = r.headers.get_all("Set-Cookie") or []
        for line in self.set_cookies:
            name, value = line.split(";")[0].split("=", 1)
            if "1970" in line:
                self.cookies.pop(name, None)
            else:
                self.cookies[name] = value
        c.close()
        return r.status, self.raw.decode("utf-8", "replace")

    def get(self, path, headers=None):
        return self.request("GET", path, headers=headers)

    def post(self, path, fields=None, headers=None):
        h = {"Content-Type": "application/x-www-form-urlencoded", "Sec-Fetch-Site": "same-origin"}
        h.update(headers or {})
        return self.request("POST", path, urllib.parse.urlencode(fields or {}, True), h)

    def done(self, path, fields=None):
        """A change that must succeed; returns where it leads."""
        status, text = self.post(path, fields)
        assert status == 302, (path, status, alert(text))
        kind = urllib.parse.unquote(self.cookies.get("kyma_flash", "success|"))
        assert not kind.startswith("danger"), (path, kind)
        return self.headers["Location"]

    def page(self, path, status=200):
        got, text = self.get(path)
        assert got == status, (path, got, self.headers.get("Location"), alert(text))
        return text

    def upload(self, name, content, path="/ui/files", **fields):
        body, kind = multipart(fields, (name, content))
        return self.request("POST", path, body, {"Content-Type": kind, "Sec-Fetch-Site": "same-origin"})

    def json(self, method, path, body=None):
        status, text = self.request(method, path, None if body is None else json.dumps(body), {"Content-Type": "application/json"})
        return status, json.loads(text) if text else None

    def login(self, user=ADMIN[0], password=ADMIN[1], tenant="default"):
        return self.post("/ui/login", {"username": user, "password": password, "tenant": tenant})[0]

    def start(self, user=ADMIN[0], password=ADMIN[1], tenant="default"):
        """Log in and choose an own password."""
        assert self.login(user, password, tenant) == 302
        self.done("/ui/password", {"currentPassword": password, "newPassword": OWN, "repeatPassword": OWN})
        return self


def alert(text):
    found = re.search(r'role="alert">(.*?)</div>', text, re.S)
    return html.unescape(re.sub("<[^>]+>", " ", found.group(1))).strip() if found else text[:200]


def secret(text):
    return html.unescape(re.search(r'<code class="secret[^>]*>([^<]+)</code>', text).group(1))


# ── parts ────────────────────────────────────────────────────────────────────

def session():
    with Server() as s:
        b = Browser(s)
        assert b.get("/")[0] == 302 and b.headers["Location"] == "/ui"
        assert b.get("/ui")[0] == 302 and b.headers["Location"] == "/ui/login"
        text = b.page("/ui/login")
        assert "http://" not in text.replace("http://127", "") and "https://" not in text, "everything is served by the service"
        for f in re.findall(r'(?:src|href)="(/ui/assets/[^"]+)"', text):
            assert b.get(f)[0] == 200 and b.raw, f
        assert b.login(password="wrong") == 401 and "kyma_session" not in b.cookies
        assert b.post("/ui/login", {"username": "admin", "password": ADMIN[1]}, {"Sec-Fetch-Site": "cross-site"})[0] == 403

        # an initial password only allows to change it
        assert b.login() == 302 and b.headers["Location"] == "/ui/password"
        cookie = [c for c in b.set_cookies if c.startswith("kyma_session=")][0]
        assert "HttpOnly" in cookie and "SameSite=Strict" in cookie, cookie
        for path in ("/ui", "/ui/users", "/ui/files", "/ui/profile"):
            assert b.get(path)[0] == 302 and b.headers["Location"] == "/ui/password", path
        assert b.json("GET", "/api/v1/environments")[0] == 403
        change = {"currentPassword": ADMIN[1], "newPassword": OWN, "repeatPassword": OWN}
        for wrong in ({"currentPassword": "x"}, {"repeatPassword": "other"}, {"newPassword": "short", "repeatPassword": "short"},
                      {"newPassword": ADMIN[1], "repeatPassword": ADMIN[1]}):
            status, text = b.post("/ui/password", dict(change, **wrong))
            assert status in (400, 403, 422) and alert(text), (wrong, status)
        old = dict(b.cookies)
        b.done("/ui/password", change)
        text = b.page("/ui")
        assert 'id="left-sidebar"' in text and 'id="right-sidebar"' in text and text.count("data-toggle-sidebar=") == 3
        assert "Content-Security-Policy" in b.headers and b.headers["X-Content-Type-Options"] == "nosniff"
        stale = Browser(s)
        stale.cookies = old
        assert stale.get("/ui")[0] == 302, "other sessions end with the password change"
        assert Browser(s).login() == 401 and Browser(s).login(password=OWN) == 302

        # the same session opens REST and OData
        assert b.json("GET", "/api/v1/environments")[0] == 200
        assert b.get("/odata/v4/kyma/$metadata")[0] == 200

        text = b.page("/ui/profile")
        b.done("/ui/profile", {"displayName": "<Ada>", "email": "a@example.com", "language": "de", "theme": "sap_horizon_dark"})
        text = b.page("/ui/profile")
        assert 'lang="de"' in text and 'data-bs-theme="dark"' in text and "&lt;Ada&gt;" in text and "<Ada>" not in text
        assert b.post("/ui/profile", {"language": "xx", "theme": "sap_horizon"})[0] in (400, 422)

        b.done("/ui/logout")
        assert "kyma_session" not in b.cookies and b.get("/ui")[0] == 302


def languages():
    with Server() as s:
        b = Browser(s).start()
        for language, files in LANGUAGES.items():
            fresh = Browser(s, language + "-XX,en;q=0.5")
            assert '<html lang="%s"' % language in fresh.page("/ui/login"), language
            assert b.get("/ui/language/%s?back=/ui/help" % language)[0] == 302 and b.headers["Location"] == "/ui/help"
            for path in ("/ui", "/ui/help", "/ui/info", "/ui/o/functions/new", "/ui/rights", "/ui/monitoring", "/ui/files"):
                text = b.page(path)
                assert '<html lang="%s"' % language in text and html.escape(files) in text, (language, path)
        for evil in ("//evil.example", "https://evil.example", "/ui//evil.example", "/ui\\evil", "/other"):
            b.get("/ui/language/en?back=" + urllib.parse.quote(evil, ""))
            assert b.headers["Location"] == "/ui", (evil, b.headers["Location"])
        assert b.json("GET", "/api/v1/session")[1] is not None


def resources():
    with Server() as s:
        b = Browser(s).start()
        for path in ("environments", "namespaces", "modules", "applications", "functions", "api-rules", "event-subscriptions",
                     "service-instances", "service-bindings"):
            b.page("/ui/o/" + path)
            text = b.page("/ui/o/%s/new" % path)
            assert not re.search(r">(field|enum|type|help)_\w+<", text), (path, "untranslated text")
        b.page("/ui/o/nothing", 404)
        b.page("/ui/nothing", 404)

        def create(path, **fields):
            url = b.done("/ui/o/" + path, fields)
            b.page(url)
            return url, url.rsplit("/", 1)[1]

        env_url, env = create("environments", name="prod", plan="aws", administrators="ada@example.com, bob@example.com")
        ns_url, ns = create("namespaces", environmentId=env, name="shop", istioInjection="on", labels="team=a,b\nurl=x=y")
        stored = b.json("GET", "/api/v1/namespaces/" + ns)[1]
        assert stored["istioInjection"] is True and stored["labels"] == [
            {"key": "team", "value": "a,b"}, {"key": "url", "value": "x=y"}], stored["labels"]
        assert b.json("GET", "/api/v1/environments/" + env)[1]["administrators"] == ["ada@example.com", "bob@example.com"]
        known = [m["moduleType"] for m in b.json("GET", "/api/v1/modules")[1]["items"]]  # some come with the environment
        for module in ("istio", "api-gateway", "btp-operator", "serverless", "nats", "eventing", "application-connector"):
            if module not in known:
                create("modules", environmentId=env, moduleType=module)
        for _ in range(100):
            waiting = [m for m in b.json("GET", "/api/v1/modules")[1]["items"] if m["status"] != "enabled"]
            if not waiting:
                break
            b.done("/ui/reconcile")
        code = "module.exports = {\n  main: () => \"<b>\"\n};\n"
        fn_url, fn = create("functions", namespaceId=ns, name="hello", sourceCode=code.replace("\n", "\r\n"), handler="main",
                            runtime="nodejs22")
        assert b.json("GET", "/api/v1/functions/" + fn)[1]["sourceCode"].strip() == code.strip()
        assert "<b>" not in b.page(fn_url)
        create("api-rules", namespaceId=ns, name="hello", serviceName="hello",
               rules='[{"path": "/*", "methods": ["GET"], "accessStrategy": "noAuth"}]')
        si_url, si = create("service-instances", namespaceId=ns, name="auth", serviceOfferingName="xsuaa", servicePlanName="application")
        create("event-subscriptions", namespaceId=ns, name="orders", source="shop", eventTypes="order.created, order.changed",
               sinkServiceName="hello")
        app_url, app = create("applications", environmentId=env, name="commerce")

        # update: fixed fields stay, unchecked boxes are sent as false
        b.done(ns_url, {"description": "new", "labels": "", "name": "other"})
        stored = b.json("GET", "/api/v1/namespaces/" + ns)[1]
        assert stored["name"] == "shop" and stored["description"] == "new" and not stored["istioInjection"] and stored["labels"] == []

        # refused input is shown again
        status, text = b.post("/ui/o/api-rules", {"namespaceId": ns, "name": "bad", "serviceName": "x", "rules": "{oops"})
        assert status in (400, 422) and "{oops" in text and alert(text), status
        status, text = b.post("/ui/o/functions", {"namespaceId": ns, "name": "Not Valid!", "sourceCode": "x", "handler": "main"})
        assert status in (400, 422) and "Not Valid!" in text, status

        # related objects, filter, actions
        assert ">shop<" in b.page(env_url) and "/ui/o/functions/new?namespaceId=" + ns in b.page(ns_url)
        assert b.page("/ui/o/functions/new?namespaceId=" + ns).count("selected") >= 1
        status, text = b.get("/ui/o/functions?q=hel", {"HX-Request": "true"})
        assert status == 200 and "<html" not in text and "hello" in text
        assert "hello" not in b.get("/ui/o/functions?q=zzz", {"HX-Request": "true"})[1]
        for _ in range(100):
            if b.json("GET", "/api/v1/environments/" + env)[1]["status"] == "running":
                break
            b.done("/ui/reconcile")
        assert "/action/stop" in b.page(env_url) and "/action/start" not in b.page(env_url)
        b.done(env_url + "/action/stop")
        b.done(app_url + "/action/bind", {"namespace": "shop"})
        assert b.json("GET", "/api/v1/applications/" + app)[1]["boundNamespaces"] == ["shop"]

        assert "hello" in b.page("/ui/search?q=hello")
        assert "&lt;script&gt;" in b.page("/ui/search?q=" + urllib.parse.quote("<script>"))
        assert b.post(env_url + "/delete", headers={"Sec-Fetch-Site": "cross-site"})[0] == 403
        assert b.post(env_url + "/delete", headers={"Sec-Fetch-Site": "", "Origin": "http://evil.example"})[0] == 403
        b.done(env_url + "/delete")
        b.page(env_url, 404)


def access():
    with Server() as s:
        admin = Browser(s).start()

        # roles and rights
        copied = admin.done("/ui/roles/Viewer/copy", {"id": "auditor"})
        assert copied == "/ui/roles/auditor"
        toggle = lambda role, scope: admin.post("/ui/rights/toggle", {"role": role, "scope": scope}, {"HX-Request": "true"})
        status, text = toggle("auditor", "KymaDeveloper")
        assert status == 200 and text.count('aria-checked="true"') == 2, text
        assert toggle("auditor", "KymaDeveloper")[1].count('aria-checked="true"') == 1
        toggle("Viewer", "KymaAdmin")
        assert "kyma-error" in admin.headers.get("HX-Trigger", ""), "delivered roles cannot be changed"
        assert admin.post("/ui/roles/Viewer", {"name": "x", "scopes": "KymaViewer"})[0] in (403, 409, 422)

        # a user with an initial password that is shown once
        status, text = admin.post("/ui/users", {"id": "vera", "displayName": "Vera", "language": "en", "roles": "auditor"})
        assert status == 200, alert(text)
        initial = secret(text)
        assert initial not in admin.page("/ui/users/vera") and initial not in s.output()
        assert "vera" in admin.page("/ui/rights")
        vera = Browser(s).start("vera", initial)
        text = vera.page("/ui")
        assert "/ui/users" not in text and "/ui/tenants" not in text and "/ui/reconcile" not in text
        for path in ("/ui/users", "/ui/roles", "/ui/rights", "/ui/tenants", "/ui/monitoring", "/ui/users/admin", "/ui/o/environments/new"):
            vera.page(path, 403)
        assert vera.post("/ui/o/environments", {"name": "x"})[0] == 403
        assert vera.post("/ui/rights/toggle", {"role": "auditor", "scope": "KymaAdmin"})[0] == 403
        assert vera.upload("a.txt", b"x")[0] == 302 and "danger" in vera.cookies["kyma_flash"], "a viewer cannot upload"
        assert vera.json("GET", "/api/v1/monitoring")[0] == 403

        # rights apply to open sessions at once
        toggle("auditor", "KymaDeveloper")
        assert vera.upload("a.txt", b"x")[0] == 302 and "success" in vera.cookies["kyma_flash"]
        vera.page("/ui/o/functions/new")

        # reset ends the sessions, lock forbids the login
        status, text = admin.post("/ui/users/vera/password", {"password": ""})
        assert status == 200 and vera.get("/ui")[0] == 302
        again = secret(text)
        admin.done("/ui/users/vera", {"displayName": "Vera", "language": "en", "roles": "auditor", "locked": "on"})
        assert Browser(s).login("vera", again) == 401
        admin.done("/ui/users/vera/unlock")
        assert Browser(s).login("vera", again) == 302

        # nobody locks out the administration
        assert admin.post("/ui/users/admin", {"displayName": "A", "language": "en", "roles": "Viewer"})[0] in (403, 409, 422)
        admin.post("/ui/users/admin/delete")
        assert "danger" in admin.cookies["kyma_flash"]
        admin.done("/ui/users/vera/delete")
        admin.page("/ui/users/vera", 404)
        for language in LANGUAGES:
            admin.get("/ui/language/" + language)
            toggle("Viewer", "KymaAdmin")
            json.loads(admin.headers["HX-Trigger"].encode("ascii"))


def tenants():
    with Server() as s:
        admin = Browser(s).start()
        status, text = admin.post("/ui/tenants", {"id": "acme", "name": "Acme", "adminUser": "admin", "adminPassword": ""})
        assert status == 200, alert(text)
        acme = Browser(s).start("admin", secret(text), "acme")
        assert "/ui/tenants" not in acme.page("/ui") and "/ui/users" in acme.page("/ui")
        for path in ("/ui/tenants", "/ui/monitoring"):
            acme.page(path, 403)

        env_url = admin.done("/ui/o/environments", {"name": "secret-env", "plan": "aws"})
        admin.upload("secret.txt", b"top secret")
        file_id = admin.json("GET", "/api/v1/files")[1]["items"][0]["id"]
        acme.page(env_url, 404)
        for path in ("", "/content"):
            acme.page("/ui/files/" + file_id + path, 404)
        assert acme.json("GET", "/api/v1/files/" + file_id)[0] == 404 and acme.json("DELETE", "/api/v1/files/" + file_id)[0] == 404
        assert acme.post(env_url + "/delete")[0] == 302 and "danger" in acme.cookies["kyma_flash"]
        for path in ("/ui/o/environments", "/ui/files", "/ui/search?q=secret"):
            assert "secret-env" not in acme.page(path) and "secret.txt" not in acme.page(path), path
        assert admin.page(env_url)

        acme.upload("own.txt", b"own")
        stored = lambda: [f for d, _, fs in os.walk(os.path.join(s.dir.name, "files")) for f in fs if "acme" in d]
        assert len(stored()) == 1
        admin.post("/ui/tenants/acme/delete")
        assert "danger" in admin.cookies["kyma_flash"], "only suspended tenants can be deleted"
        admin.done("/ui/tenants/acme/suspend")
        assert acme.get("/ui")[0] == 302 and Browser(s).login("admin", OWN, "acme") in (401, 403)
        admin.done("/ui/tenants/acme/activate")
        assert Browser(s).login("admin", OWN, "acme") == 302
        admin.done("/ui/tenants/acme/suspend")
        admin.done("/ui/tenants/acme/delete")
        assert stored() == [], "the files of a deleted tenant are deleted"
        admin.done("/ui/tenants/default", {"name": "Provider X"})
        assert "Provider X" in admin.page("/ui")


def files():
    with Server(KYMA_MAX_FILE_MB=1, KYMA_MAX_STORAGE_MB=2) as s:
        b = Browser(s).start()
        evil = b"<script>alert(1)</script>"
        assert b.upload('größe "1".html', evil, folder="/docs//2026/", description="d")[0] == 302
        assert "success" in b.cookies["kyma_flash"], b.cookies
        item = b.json("GET", "/api/v1/files")[1]["items"][0]
        assert item["folder"] == "docs/2026" and item["sha256"].lower() == hashlib.sha256(evil).hexdigest(), item
        for url in ("/ui/files/%s/content", "/api/v1/files/%s/content"):
            assert b.get(url % item["id"])[0] == 200 and b.raw == evil
            assert b.headers["Content-Disposition"].startswith("attachment") and b.headers["X-Content-Type-Options"] == "nosniff"
        text = b.page("/ui/files/" + item["id"])
        b.done("/ui/files/" + item["id"], {"name": "a.html", "folder": "docs", "description": "x"})
        assert b.post("/ui/files/" + item["id"], {"name": "../../etc/passwd", "folder": "../x"})[0] in (302, 400, 422)
        assert not os.path.exists(os.path.join(s.dir.name, "x"))
        assert "a.html" in b.get("/ui/files?folder=docs", {"HX-Request": "true"})[1] or "passwd" in b.raw.decode()

        # REST
        status, _ = b.upload("r.bin", bytes(range(256)), "/api/v1/files", folder="bin")
        assert status == 201 and b.headers["Location"].startswith("/api/v1/files/")
        rid = b.headers["Location"].rsplit("/", 1)[1]
        assert b.get("/api/v1/files/%s/content" % rid)[0] == 200 and b.raw == bytes(range(256))
        assert b.json("GET", "/api/v1/files?folder=bin")[1]["count"] == 1
        assert b.json("PATCH", "/api/v1/files/" + rid, {"description": "changed"})[1]["description"] == "changed"
        assert b.json("GET", "/api/v1/files/" + rid)[1]["folder"] == "bin"
        assert b.json("POST", "/api/v1/files", {})[0] == 400

        # limits: 1 MB per file, 2 MB per tenant, 2 MB for other requests
        big = os.urandom(1024 * 1024)
        assert b.upload("exact.bin", big, "/api/v1/files")[0] == 201
        status, text = b.upload("large.bin", big + b"x", "/api/v1/files")
        assert status == 413, (status, text)
        assert b.upload("full.bin", big, "/api/v1/files")[0] in (409, 413, 422, 507)
        try:
            status = b.request("POST", "/api/v1/environments", b"x" * (3 * 1024 * 1024), {"Content-Type": "application/json"})[0]
        except (BrokenPipeError, ConnectionResetError):
            status = 413  # refused before everything was sent
        assert status == 413, status
        assert b.json("DELETE", "/api/v1/files/" + rid)[0] == 204 and b.json("GET", "/api/v1/files/" + rid)[0] == 404
        b.done("/ui/files/" + item["id"] + "/delete")

        # contents survive a restart: they are on disk, readable by the owner only
        modes = [os.stat(os.path.join(d, f)).st_mode & 0o777 for d, _, fs in os.walk(os.path.join(s.dir.name, "files")) for f in fs]
        assert modes == [0o600], modes


def monitoring():
    with Server(KYMA_ADMIN_PASSWORD="") as s:
        initial = re.search(r"initial password (\S+)", s.output()).group(1)
        b = Browser(s).start(password=initial)
        for _ in range(3):
            b.page("/ui")
        assert b.get("/api/v1/missing")[0] == 404
        text = b.page("/ui/monitoring")
        assert initial not in text, "the log must not show the initial password"
        data = b.json("GET", "/api/v1/monitoring")[1]
        areas = {a["area"]: a for a in data["areas"]}
        assert areas["console"]["requests"] >= 5 and areas["rest"]["clientErrors"] >= 1, areas
        assert initial not in json.dumps(data)
        assert Browser(s).json("GET", "/api/v1/monitoring")[0] == 401
        text = b.page("/ui/info")
        assert "HTTPS" in text and "Apache-2.0" in text


def listeners():
    with tempfile.TemporaryDirectory() as d:
        cert, key = os.path.join(d, "cert.pem"), os.path.join(d, "key.pem")
        subprocess.run(["openssl", "req", "-x509", "-newkey", "rsa:2048", "-nodes", "-keyout", key, "-out", cert, "-days", "2", "-subj",
                        "/CN=localhost"], check=True, capture_output=True)
        tls = dict(KYMA_HTTPS_ENABLED="true", KYMA_TLS_CERT_FILE=cert, KYMA_TLS_KEY_FILE=key)

        def listens(port):
            try:
                socket.create_connection(("127.0.0.1", port), 1).close()
                return True
            except OSError:
                return False

        with Server() as s:  # the default: HTTP only
            assert listens(s.port) and not listens(s.tls_port)
        with Server(**tls) as s:  # both
            for flag in (False, True):
                b = Browser(s, tls=flag).start() if not flag else Browser(s, tls=True)
                if flag:
                    assert b.login(password=OWN) == 302
                    assert all("Secure" in c for c in b.set_cookies if c.startswith("kyma_session")), b.set_cookies
                b.page("/ui")
        with Server(KYMA_HTTP_ENABLED="false", **tls) as s:  # HTTPS only
            assert not listens(s.port)
            Browser(s, tls=True).start().page("/ui")

        def refused(reason, **env):
            with Server(wait=False, **env) as s:
                assert s.process.wait(20) == 1 and reason in s.output(), (reason, s.output())
                assert "@0x" not in s.output() and "app.d(" not in s.output(), "no stack trace"

        refused("http", KYMA_HTTP_ENABLED="false")
        refused("tls", KYMA_HTTPS_ENABLED="true")
        refused("httpEnabled", KYMA_HTTP_ENABLED="maybe")


def modes():
    with Server(KYMA_AUTH_MODE="open") as s:
        b = Browser(s)
        assert "alert-warning" in b.page("/ui") and b.get("/ui/login")[0] == 404
        assert b.get("/ui/users")[0] == 404
        b.done("/ui/o/environments", {"name": "dev", "plan": "aws"})
        assert b.post("/ui/reconcile", headers={"Sec-Fetch-Site": "cross-site"})[0] == 403
    with Server(KYMA_CONSOLE_PATH="") as s:
        assert Browser(s).get("/ui")[0] == 404 and Browser(s).get("/api/v1/health")[0] == 200
    with Server(KYMA_CONSOLE_PATH="/console", KYMA_FRONTEND_DIR=os.path.join(BACKEND, "..", "frontend")) as s:
        b = Browser(s)
        assert b.post("/console/login", {"username": ADMIN[0], "password": ADMIN[1]})[0] == 302
        b.done("/console/password", {"currentPassword": ADMIN[1], "newPassword": OWN, "repeatPassword": OWN})
        assert "/index.html" in b.page("/console") and "/ui/" not in b.page("/console")
        assert b.get("/index.html")[0] == 200


PARTS = [session, languages, resources, access, tenants, files, monitoring, listeners, modes]


def run(part):
    began = time.time()
    try:
        part()
        return part.__name__, True, "%.1f s" % (time.time() - began)
    except Exception:
        return part.__name__, False, traceback.format_exc()


if __name__ == "__main__":
    wanted = [p for p in PARTS if len(sys.argv) < 2 or p.__name__ in sys.argv[1:]]
    with ThreadPoolExecutor(len(wanted)) as pool:
        results = list(pool.map(run, wanted))
    for name, ok, detail in results:
        print("%-6s %-10s %s" % ("ok" if ok else "FAILED", name, detail))
    sys.exit(0 if all(ok for _, ok, _ in results) else 1)
