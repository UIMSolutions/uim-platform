#!/usr/bin/env python3
"""End-to-end test of the web console (/ui), the file storage and the monitoring.

  dub build && python3 tests/console_test.py [path/to/server]

Can run at the same time as api_test.py, whose helpers it uses.
"""
import sys
sys.dont_write_bytecode = True  # no __pycache__ in the project
import html, http.client, http.cookies, json, os, re, tempfile, urllib.parse
import api_test as t
from api_test import ADMIN_PW, API, ODATA, call, check, expect

LANGUAGES = {"en": "File storage", "de": "Dateiablage", "fr": "Stockage de fichiers", "es": "Almacén de archivos",
             "ja": "ファイルストレージ", "tr": "Dosya deposu"}


def multipart(fields, file=None):
    mark = "----agentry-test-boundary"
    out = b""
    for k, v in fields.items():
        out += ('--%s\r\nContent-Disposition: form-data; name="%s"\r\n\r\n%s\r\n' % (mark, k, v)).encode()
    if file:
        out += ('--%s\r\nContent-Disposition: form-data; name="file"; filename="%s"\r\nContent-Type: text/html\r\n\r\n' % (mark, file[0])).encode()
        out += file[1] + b"\r\n"
    return out + ("--%s--\r\n" % mark).encode(), "multipart/form-data; boundary=" + mark


class Browser:
    """Keeps cookies; does not follow redirects."""

    def __init__(self, language="en"):
        self.cookies, self.language, self.headers = {}, language, {}

    def request(self, method, path, body=None, headers=None):
        c = http.client.HTTPConnection("127.0.0.1", t.PORT, timeout=20)
        h = {"Accept-Language": self.language, "Cookie": "; ".join("%s=%s" % x for x in self.cookies.items())}
        h.update(headers or {})
        c.request(method, path, body, h)
        r = c.getresponse()
        raw = r.read()
        self.headers = r.headers
        for line in r.headers.get_all("Set-Cookie") or []:
            name, value = line.split(";")[0].split("=", 1)
            if "1970" in line:
                self.cookies.pop(name, None)
            else:
                self.cookies[name] = value
            self.last_cookie = line
        c.close()
        self.raw = raw
        return r.status, raw.decode("utf-8", "replace")

    def get(self, path, **headers):
        return self.request("GET", path, headers={k.replace("_", "-"): v for k, v in headers.items()})

    def post(self, path, fields=None, csrf=True, headers=None):
        fields = dict(fields or {})
        if csrf:
            fields["_csrf"] = self.cookies.get("agentry_csrf", "")
        h = {"Content-Type": "application/x-www-form-urlencoded"}
        h.update(headers or {})
        return self.request("POST", path, urllib.parse.urlencode(fields, True), h)

    def login(self, user, password, tenant="default"):
        self.get("/ui/login")
        return self.post("/ui/login", {"username": user, "password": password, "tenant": tenant})

    def upload(self, name, content, **fields):
        body, kind = multipart(dict(fields, _csrf=self.cookies.get("agentry_csrf", "")), (name, content))
        return self.request("POST", "/ui/files", body, {"Content-Type": kind})


def api_upload(token, name, content, **fields):
    body, kind = multipart(fields, (name, content))
    return raw(token, "POST", API + "/files", body, {"Content-Type": kind})


def raw(token, method, path, body=None, headers=None):
    c = http.client.HTTPConnection("127.0.0.1", t.PORT, timeout=20)
    c.request(method, path, body, dict(headers or {}, Authorization="Bearer " + token))
    r = c.getresponse()
    data = r.read()
    c.close()
    try:
        return r.status, json.loads(data), r.headers
    except ValueError:
        return r.status, data, r.headers


def user_token(admin, name, roles):
    expect("user " + name, 201, call("POST", ODATA + "/Users", {"id": name, "displayName": name.title(), "roles": roles,
           "password": "some-long-pw-1", "mustChangePassword": False}, admin))
    s, b = t.login(name, "some-long-pw-1")
    if s == 200 and b["user"]["mustChangePassword"]:
        b = call("POST", "/auth/password", {"currentPassword": "some-long-pw-1", "newPassword": "some-long-pw-2"}, b["access_token"])[1]
    return b["access_token"]


def test_files(admin, data):
    viewer, operator = user_token(admin, "vera", ["viewer"]), user_token(admin, "otto", ["operator"])
    content = "<script>alert('ü')</script>".encode()
    s, made, h = api_upload(operator, "Prüf bericht.html", content, folder="/release//2026/", description="Q1")
    check("upload", s == 201, made)
    f = made["data"]
    check("metadata", (f["name"], f["folder"], f["sizeBytes"], f["createdBy"]) == ("Prüf bericht.html", "release/2026", len(content), "otto"), f)
    s, body, h = raw(viewer, "GET", "%s/files/%s/content" % (API, f["id"]))
    check("download", s == 200 and body == content, body)
    check("never shown inline", h["Content-Disposition"].startswith("attachment") and h["X-Content-Type-Options"] == "nosniff", dict(h))
    check("viewer cannot upload", api_upload(viewer, "a.txt", b"x")[0] == 403)
    check("operator cannot delete", raw(operator, "DELETE", "%s/files/%s" % (API, f["id"]))[0] == 403)
    check("same path twice", api_upload(operator, "Prüf bericht.html", b"x", folder="release/2026")[0] == 422)
    check("without file", api_upload(operator, "", b"x")[0] == 400)
    for folder in ("../up", "a/../../b", "a/./b", "a\\..\\b"):
        s, b, _ = api_upload(operator, "x.txt", b"x", folder=folder)
        check("folder " + folder, s == 400, b)
    check("path in the name", api_upload(operator, "../../etc/passwd", b"x")[0] == 400)
    check("too large file", api_upload(operator, "big.bin", b"x" * (1024 * 1024 + 1))[0] in (400, 413, 422))
    # refused by the header, before the body is sent
    for path, size in ((API + "/files", 3 << 20), (ODATA + "/MobileApplications", 9 << 20), ("/auth/login", 1 << 20)):
        r = raw(operator, "POST", path, headers={"Content-Length": str(size)})
        check("too large request " + path, r[0] in (400, 413), r[:2])  # 400: over the limit of the whole server
    check("exactly the limit", api_upload(operator, "max.bin", b"x" * 1024 * 1024)[0] == 201)
    check("quota", api_upload(operator, "more.bin", b"x" * 1024 * 1024)[0] == 422)
    listed = expect("OData Files", 200, call("GET", ODATA + "/Files?$orderby=name", token=viewer))["value"]
    check("two files", len(listed) == 2, listed)
    check("no insert by OData", call("POST", ODATA + "/Files", {"name": "x"}, admin)[0] in (403, 405, 422))
    expect("move", 200, call("PATCH", ODATA + "/Files('%s')" % f["id"], {"folder": "archive"}, operator))
    check("bytes stay", raw(viewer, "GET", "%s/files/%s/content" % (API, f["id"]))[1] == content)
    check("in the search", any(x["type"] == "files" for x in call("GET", API + "/search?q=bericht", token=viewer)[1]["hits"]))
    expect("tenant", 201, call("POST", ODATA + "/Tenants", {"id": "beta", "name": "Beta", "plan": "free", "contactEmail": "b@example.com",
                                                            "adminUser": "root", "adminPassword": "beta-first-pw1"}, admin))
    b = expect("beta login", 200, t.login("root", "beta-first-pw1", "beta"))["access_token"]
    b = expect("beta password", 200, call("POST", "/auth/password", {"currentPassword": "beta-first-pw1", "newPassword": "beta-second-pw2"}, b))["access_token"]
    check("foreign file", raw(b, "GET", "%s/files/%s/content" % (API, f["id"]))[0] == 404 and call("GET", ODATA + "/Files", token=b)[1]["value"] == [])
    s, own, _ = api_upload(b, "own.txt", b"beta")
    check("own quota", s == 201, own)
    check("monitoring is for the provider", call("GET", API + "/monitoring", token=b)[0] == 403 and call("GET", API + "/monitoring", token=viewer)[0] == 403)
    m = expect("monitoring", 200, call("GET", API + "/monitoring", token=admin))
    check("no secrets in the monitoring", ADMIN_PW not in json.dumps(m), m)
    beta = [os.path.join(d, n) for d, _, names in os.walk(data) for n in names if own["data"]["id"] in n]
    check("content on disk", len(beta) == 1, beta)
    expect("offboard", 204, call("DELETE", ODATA + "/Tenants('beta')", token=admin))
    check("content of the tenant is deleted", not any(map(os.path.exists, beta)), beta)
    check("delete", raw(admin, "DELETE", "%s/files/%s" % (API, f["id"]))[0] in (200, 204))
    check("gone", raw(admin, "GET", "%s/files/%s/content" % (API, f["id"]))[0] == 404)
    expect("role without users", 201, call("POST", ODATA + "/Roles", {"id": "qa", "name": "QA", "scopes": ["Operate"]}, admin))


def rows_of(page):
    return re.findall(r"<tr>.*?</tr>", page, re.S)


def test_console(admin):
    b = Browser()
    check("login needed", b.get("/ui")[0] == 302 and b.headers["Location"].endswith("/ui/login"), dict(b.headers))
    s, page = b.get("/ui/login")
    check("login page", s == 200 and 'name="_csrf"' in page, page)
    check("no CSRF token", b.post("/ui/login", {"username": "admin", "password": ADMIN_PW}, csrf=False)[0] == 403)
    check("wrong password", b.post("/ui/login", {"username": "admin", "password": "x"})[0] == 401)
    for header in ("de-AT,de;q=0.9", ",;,", "xx;q=;", "ja"):
        s, page = Browser(header).get("/ui/login")
        check("Accept-Language " + header, s == 200 and 'lang="%s"' % (header[:2] if header[0] in "dj" else "en") in page)
    s, _ = b.login("admin", ADMIN_PW)
    check("login", s == 302, _)
    check("cookie", "agentry_token" in b.cookies)
    s, page = b.get("/ui")
    check("overview", s == 200 and 'id="left-sidebar"' in page and 'id="right-sidebar"' in page, page)
    csp = b.headers["Content-Security-Policy"]
    check("strict policy", "unsafe" not in csp and "default-src 'self'" in csp)
    check("nothing from other servers", not re.search(r'(src|href|action)="(https?:)?//', page))
    check("nothing the policy forbids", not re.search(r"<script(?![^>]*src=)| style=| on[a-z]+=", page))
    assets = set(re.findall(r'(?:src|href)="(/ui/assets/[^"#]+)', page))
    check("assets", len(assets) >= 6, assets)
    sprite = Browser()
    icons = set(re.findall(r'<symbol id="([^"]+)"', sprite.get("/ui/assets/icons.svg")[1]))
    for a in assets:
        s, _ = b.get(html.unescape(a))
        check(a, s == 200 and "immutable" in b.headers["Cache-Control"])
        s, _ = b.get(html.unescape(a), Accept_Encoding="gzip")
        check(a + " compressed", s == 200 and b.headers["Content-Encoding"] == "gzip" and b.raw[:2] == b"\x1f\x8b")
        check(a + " has a length", b.headers["Content-Length"] == str(len(b.raw)), dict(b.headers))
    check("unknown asset", b.get("/ui/assets/..%2fapp.d")[0] == 404)

    # an application by the form, with a name that is not HTML
    s, page = b.post("/ui/o/apps", {"name": "<b>Fö & Co</b>", "packageName": "com.example.x", "platform": "android"})
    check("create", s == 302, page)
    app = b.headers["Location"]
    s, page = b.get(app)
    check("escaped", s == 200 and "&lt;b&gt;Fö &amp; Co&lt;/b&gt;" in page and "<b>Fö" not in page, page)
    check("flash", "alert-success" in page and "alert-success" not in b.get(app)[1])
    check("change without token", b.post(app, {"name": "x"}, csrf=False)[0] == 403)
    s, page = b.post(app, {"name": "x", "packageName": "invalid"})
    check("refused change keeps the form", s in (400, 422) and "alert-danger" in page and 'name="packageName"' in page, page)
    s, page = b.get("/ui/o/apps?q=co", HX_Request="true")
    check("htmx gets the table only", s == 200 and "<table" in page and "<html" not in page, page)

    # all pages, all languages
    keys = sorted(set(re.findall(r'href="/ui/o/([^"/?]+)"', b.get("/ui")[1])))
    check("navigation", len(keys) >= 14, keys)
    paths = ["/ui", "/ui/files", "/ui/rights", "/ui/monitoring", "/ui/profile", "/ui/password", "/ui/search?q=co", "/ui/nothing",
             "/ui/panel/notifications", app, "/ui/o/users/admin", "/ui/o/roles/viewer"]
    paths += ["/ui/o/" + k for k in keys] + ["/ui/o/%s/new" % k for k in keys if k != "audit"]
    for language, files in LANGUAGES.items():
        check("switch to " + language, b.get("/ui/language/%s?back=/ui/files" % language)[0] == 302 and b.headers["Location"].endswith("/ui/files"))
        for path in paths:
            s, page = b.get(path)
            check("%s in %s" % (path, language), s == (404 if path == "/ui/nothing" else 200), page)
            text = html.unescape(re.sub(r"<[^>]+>", " ", page))
            untranslated = re.findall(r"\b(?:c|nav|one|enum|scope|chelp|fail|group|error|col|kpi|notif)_?[A-Za-z]*_[A-Za-z_]+\b|\bcol[A-Z]\w+|\bkpi[A-Z]\w+", text)
            check("texts of %s in %s" % (path, language), not untranslated, untranslated)
            used = set(re.findall(r'icons\.svg[^"#]*#([^"]*)"', page))
            check("icons of " + path, used <= icons, used - icons)
            if path == "/ui":
                check("language " + language, '<html lang="%s"' % language in page and files in page)
    check("profile has the language", call("GET", "/auth/me", token=admin)[1]["language"] == "tr")
    for target in ("https://evil.example", "//evil.example", "/ui//evil.example", "/uix", "/ui/\\evil"):
        b.get("/ui/language/en?back=" + urllib.parse.quote(target, safe=""))
        check("no open redirect " + target, urllib.parse.urlparse(b.headers["Location"]).path == "/ui", b.headers["Location"])

    # files
    s, _ = b.upload("Handbuch ä.txt", b"content", folder="docs")
    check("upload", s == 302 and "docs" in b.headers["Location"], _)
    s, page = b.get("/ui/files?folder=docs")
    check("listed", "Handbuch ä.txt" in page and "alert-success" in page, page)
    href = re.search(r'href="(/ui/files/[^"]+/download)"', page).group(1)
    s, body = b.get(href)
    check("download", s == 200 and body == "content" and b.headers["Content-Disposition"].startswith("attachment"))
    body, kind = multipart({}, ("evil.txt", b"x"))
    check("upload without token", b.request("POST", "/ui/files", body, {"Content-Type": kind})[0] == 403)

    # rights
    s, page = b.get("/ui/rights")
    check("matrix", 'role="switch"' in page and "vera" in page and "administrator" in page, page)
    check("built-in roles are locked", "right-viewer-" not in page and "right-qa-Manage" in page)
    hx = {"HX-Request": "true", "X-CSRF-Token": b.cookies["agentry_csrf"]}
    s, row = b.post("/ui/rights/toggle", {"role": "qa", "scope": "Manage"}, csrf=False, headers=hx)
    check("grant", s == 200 and row.count('aria-checked="true"') == 2 and row.strip().startswith("<tr"), row)
    check("stored", call("GET", ODATA + "/Roles('qa')", token=admin)[1]["scopes"] == ["Read", "Operate", "Manage"])
    s, row = b.post("/ui/rights/toggle", {"role": "qa", "scope": "Manage"}, csrf=False, headers=hx)
    check("revoke", row.count('aria-checked="true"') == 1, row)
    s, row = b.post("/ui/rights/toggle", {"role": "viewer", "scope": "Admin"}, csrf=False, headers=hx)
    check("built-in role", "agentry-error" in (b.headers["HX-Trigger"] or "") and call("GET", ODATA + "/Roles('viewer')", token=admin)[1]["scopes"] == ["Read"])
    check("toggle without token", b.post("/ui/rights/toggle", {"role": "qa", "scope": "Admin"}, csrf=False)[0] == 403)
    check("copy a role", b.post("/ui/roles/developer/copy", {"id": "dev2"})[0] == 302 and
          call("GET", ODATA + "/Roles('dev2')", token=admin)[1].get("scopes") == call("GET", ODATA + "/Roles('developer')", token=admin)[1]["scopes"])
    s, _ = b.post("/ui/o/users", {"id": "nina", "displayName": "Nina", "roles": ["viewer", "qa"], "password": "quite-first-pw1", "language": "fr", "mustChangePassword": "on"})
    check("create a user", s == 302 and call("GET", ODATA + "/Users('nina')", token=admin)[1]["roles"] == ["viewer", "qa"], _)
    check("delete", b.post(app + "/delete")[0] == 302 and b.get(app)[0] == 404)

    # a user without rights
    v = Browser()
    s, _ = v.login("nina", "quite-first-pw1")
    check("password has to be changed", v.headers["Location"].endswith("/ui/password") and v.get("/ui/files")[0] == 302)
    s, page = v.post("/ui/password", {"currentPassword": "quite-first-pw1", "newPassword": "quite-second-pw2", "repeatPassword": "other"})
    check("passwords differ", s == 400)
    s, page = v.post("/ui/password", {"currentPassword": "quite-first-pw1", "newPassword": "quite-second-pw2", "repeatPassword": "quite-second-pw2"})
    check("password changed", s == 302, page)
    s, page = v.get("/ui")
    check("French by the profile", '<html lang="fr"' in page)
    check("no administration", "/ui/o/users" not in page and "/ui/rights" not in page and "/ui/monitoring" not in page)
    for path in ("/ui/o/users", "/ui/o/roles", "/ui/o/audit", "/ui/o/tenants", "/ui/rights", "/ui/monitoring", "/ui/o/apps/new"):
        check("viewer: " + path, v.get(path)[0] in (403, 404))
    for path in ("/ui/o/apps", "/ui/rights/toggle", "/ui/roles/viewer/copy", "/ui/o/users/admin", "/ui/o/users/admin/delete"):
        check("viewer cannot post " + path, v.post(path, {"id": "x", "name": "x"})[0] == 403)
    call("PATCH", ODATA + "/Users('nina')", {"locked": True}, admin)
    check("locked at once", v.get("/ui")[0] == 302)

    token = b.cookies["agentry_token"]
    check("logout", b.post("/ui/logout")[0] == 302 and "agentry_token" not in b.cookies)
    b.cookies["agentry_token"] = token
    check("token is revoked", b.get("/ui")[0] == 302)
    check("the console cookie does not open the API", b.get(API + "/devices")[0] == 401)


def main():
    with tempfile.TemporaryDirectory() as data, \
            t.Server(data, AGENTRY_MAX_FILE_MB="1", AGENTRY_MAX_STORAGE_MB="2") as server:
        admin = t.token_of("admin", ADMIN_PW)
        before = set(os.listdir(tempfile.gettempdir()))
        test_files(admin, data)
        test_console(admin)
        left = {n for n in set(os.listdir(tempfile.gettempdir())) - before if n.startswith("vtmp")}
        check("no temporary files left", not left, left)
        check("no errors in the log", "Exception" not in server.output() and "agentry console:" not in server.output(), server.output()[-800:])
    t.finish()


if __name__ == "__main__":
    main()
