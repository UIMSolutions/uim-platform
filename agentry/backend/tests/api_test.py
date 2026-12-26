#!/usr/bin/env python3
"""End-to-end test of the HTTP adapters: login, authorization, tenancy, resources.

  dub build && python3 tests/api_test.py [path/to/server]

Starts its own server (free port, temporary data directory) and stops it again.
Needs only the Python standard library.
"""
import http.server, json, os, pathlib, socket, subprocess, sys, tempfile, threading, time, urllib.error, urllib.parse, urllib.request

ROOT = pathlib.Path(__file__).resolve().parent.parent
SERVER = sys.argv[1] if len(sys.argv) > 1 else str(ROOT / "build" / "uim-agentry-platform-service")
ADMIN_PW, API, ODATA = "First-pass-2026", "/api/v1/agentry", "/odata/v4/agentry"
failures = checks = 0


def free_port():
    with socket.socket() as s:
        s.bind(("127.0.0.1", 0))
        return s.getsockname()[1]


PORT = free_port()


def call(method, path, body=None, token=None, headers=None):
    h = dict(headers or {})
    if token:
        h["Authorization"] = "Bearer " + token
    data = None
    if body is not None:
        data, h["Content-Type"] = json.dumps(body).encode(), "application/json"
    req = urllib.request.Request("http://127.0.0.1:%d%s" % (PORT, path), data, h, method=method)
    try:
        with urllib.request.urlopen(req, timeout=20) as r:
            status, raw = r.status, r.read().decode()
    except urllib.error.HTTPError as e:
        status, raw = e.code, e.read().decode()
    try:
        return status, json.loads(raw) if raw else {}
    except ValueError:
        return status, raw


def check(name, ok, info=""):
    global failures, checks
    checks += 1
    if not ok:
        failures += 1
        print("FAIL", name, str(info)[:400])


def expect(name, status, result):
    check("%s: expected %s, got %s" % (name, status, result[0]), result[0] == status, result[1])
    return result[1] if isinstance(result[1], dict) else {}


def code(result):
    return result[1].get("error", {}).get("code") if isinstance(result[1], dict) else None


def login(user, password, tenant="default"):
    return call("POST", "/auth/login", {"username": user, "password": password, "tenant": tenant})


def token_of(user, password, tenant="default"):
    return expect("login " + user, 200, login(user, password, tenant)).get("access_token")


def create(name, collection, body, token):
    return expect("create " + name, 201, call("POST", ODATA + "/" + collection, body, token)).get("id")


def action(name, body, token):
    return call("POST", ODATA + "/" + name, body, token)


def test_gate(admin):
    for path in (API + "/devices", ODATA + "/Devices", ODATA + "/$metadata", "/rest/v1/agentry/app-definitions", "/auth/me",
                 API + "/nothing", ODATA + "/$batch", ODATA, API + "/users"):
        check("401 without token " + path, call("GET", path)[0] == 401)
    # the gate must not be bypassed by another spelling of the path
    for path in ("//api/v1/agentry/devices", "/%61pi/v1/agentry/devices", "/x/../api/v1/agentry/devices", "/api/v1/agentry//devices",
                 "/API/v1/agentry/devices", "/api/v1/agentry/devices/"):
        status = call("GET", path)[0]
        check("no bypass by " + path, status in (400, 401, 404), status)
    check("401 for a forged token", call("GET", "/auth/me", token=admin[:-3] + "abc")[0] == 401)
    check("401 with headers only", call("GET", API + "/users", headers={"X-User-Id": "admin", "X-Tenant-Id": "default"})[0] == 401)
    check("health is public", call("GET", "/api/v1/health")[0] == 200)


def test_users(admin):
    U = ODATA + "/Users"
    ada = {"id": "Ada", "displayName": "Ada L", "email": "ada@example.com", "roles": ["viewer"], "password": "initial-pass-1"}
    made = expect("create user", 201, call("POST", U, ada, admin))
    check("name is normalised", made.get("id") == "ada", made)
    check("no secrets in the answer", not any("assword" in k and k != "mustChangePassword" for k in made), made)
    expect("duplicate user", 409, call("POST", U, ada, admin))
    expect("weak password", 400, call("POST", U, dict(ada, id="bob", password="short"), admin))
    expect("unknown role", 400, call("POST", U, dict(ada, id="bob", roles=["root"]), admin))

    s, first = login("ada", "initial-pass-1")
    check("must change", first["user"]["mustChangePassword"] is True, first)
    t = first["access_token"]
    check("blocked until changed", code(call("GET", ODATA + "/Devices", token=t)) == "PasswordChangeRequired")
    check("wrong current", code(call("POST", "/auth/password", {"currentPassword": "x", "newPassword": "brand-new-pass-1"}, t)) == "WrongPassword")
    check("weak new", code(call("POST", "/auth/password", {"currentPassword": "initial-pass-1", "newPassword": "short"}, t)) == "WeakPassword")
    check("same new", code(call("POST", "/auth/password", {"currentPassword": "initial-pass-1", "newPassword": "initial-pass-1"}, t)) == "SamePassword")
    t2 = expect("change password", 200, call("POST", "/auth/password", {"currentPassword": "initial-pass-1", "newPassword": "brand-new-pass-1"}, t))["access_token"]
    check("old session ended", call("GET", "/auth/me", token=t)[0] == 401)
    check("viewer reads", call("GET", ODATA + "/Devices", token=t2)[0] == 200)
    check("viewer cannot write", call("POST", ODATA + "/MobileApplications", {"name": "x", "packageName": "a.b"}, t2)[0] == 403)
    check("viewer cannot write by REST", call("POST", API + "/mobile-applications", {"name": "x", "packageName": "a.b"}, t2)[0] == 403)
    check("viewer cannot use the REST interface to write", call("POST", "/rest/v1/agentry/app-definitions", {"name": "x"}, t2)[0] == 403)
    check("viewer cannot run actions", action("StartSyncSession", {"id": "x"}, t2)[0] == 403)
    for p in (U, ODATA + "/AuditLog", API + "/users", API + "/audit-log", ODATA + "/Roles", ODATA + "/Tenants"):
        check("viewer cannot read " + p, call("GET", p, token=t2)[0] == 403)

    prof = expect("profile", 200, call("PATCH", "/auth/me", {"language": "de", "displayName": "Ada Lovelace"}, t2))
    check("profile saved", prof["language"] == "de" and prof["displayName"] == "Ada Lovelace", prof)
    check("profile cannot raise rights", expect("me", 200, call("PATCH", "/auth/me", {"roles": ["administrator"]}, t2))["scopes"] == ["Read"])

    expect("grant role", 200, call("PATCH", U + "('ada')", {"roles": ["developer"]}, admin))
    check("new role applies at once", "Manage" in call("GET", "/auth/me", token=t2)[1]["scopes"])
    expect("lock", 200, call("PATCH", U + "('ada')", {"locked": True}, admin))
    check("locked user is out", call("GET", "/auth/me", token=t2)[0] == 401)
    check("locked cannot log in", code(login("ada", "brand-new-pass-1")) == "InvalidCredentials")
    expect("unlock", 200, call("PATCH", U + "('ada')", {"locked": False}, admin))

    for _ in range(5):
        login("ada", "wrong-password")
    check("locked after 5 failures", login("ada", "brand-new-pass-1")[0] == 401)
    expect("reset", 200, call("PATCH", U + "('ada')", {"password": "after-lock-pass1", "mustChangePassword": False}, admin))
    t3 = token_of("ada", "after-lock-pass1")
    expect("logout", 200, call("POST", "/auth/logout", {}, t3))
    check("logged out", call("GET", "/auth/me", token=t3)[0] == 401)

    expect("last admin stays", 422, call("PATCH", U + "('admin')", {"roles": ["viewer"]}, admin))
    expect("cannot delete yourself", 422, call("DELETE", U + "('admin')", token=admin))

    R = ODATA + "/Roles"
    expect("create role", 201, call("POST", R, {"id": "support", "name": "Support", "scopes": ["Operate"]}, admin))
    check("Read is implied", call("GET", R + "('support')", token=admin)[1]["scopes"] == ["Read", "Operate"])
    expect("bad scope", 400, call("POST", R, {"id": "x", "scopes": ["Root"]}, admin))
    expect("built-in role", 422, call("PATCH", R + "('viewer')", {"scopes": ["Read", "Admin"]}, admin))
    expect("assign", 200, call("PATCH", U + "('ada')", {"roles": ["support"]}, admin))
    expect("role in use", 422, call("DELETE", R + "('support')", token=admin))
    log = expect("audit log", 200, call("GET", ODATA + "/AuditLog?$top=500", token=admin))["value"]
    check("failed logins are logged", any(e["event"] == "login.failed" and not e["success"] for e in log))
    check("changes are logged", any("Users" in e["subject"] or e["subject"] == "support" for e in log), log[:3])
    check("audit log is read only", call("DELETE", ODATA + "/AuditLog('%s')" % log[0]["id"], token=admin)[0] in (403, 405))
    check("no password in the log", "initial-pass-1" not in json.dumps(log))


def test_agentry(admin, push):
    app = create("app", "MobileApplications", {"name": "Field Service", "packageName": "com.example.fs", "pushNotificationsEnabled": True}, admin)
    d = create("definition", "AppDefinitions", {"applicationId": app, "name": "Main", "definitionContent": "{}"}, admin)
    meta = lambda **k: call("POST", ODATA + "/MetadataObjects", dict(definitionId=d, **k), admin)
    expect("module", 201, meta(type="module", name="Work"))
    expect("object", 201, meta(type="object", name="Order", moduleName="Work", configuration='{"keyProperty":"id","properties":[{"name":"id"}]}'))
    expect("bad name", 400, meta(type="module", name="1 bad"))
    expect("generate", 200, action("GenerateAppDefinition", {"id": d}, admin))
    check("content generated", "Order" in call("GET", ODATA + "/AppDefinitions('%s')" % d, token=admin)[1]["definitionContent"])
    expect("publish", 200, action("PublishAppDefinition", {"id": d}, admin))
    expect("published metadata is fixed", 422, meta(type="module", name="Late"))

    t = create("table", "DataTables", {"applicationId": app, "name": "Priorities", "keyField": "id", "records": '[{"id":1},{"id":2}]'}, admin)
    check("records counted", call("GET", ODATA + "/DataTables('%s')" % t, token=admin)[1]["recordCount"] == 2)
    create("transmit", "TransmitConfigurations", {"applicationId": app, "name": "Wifi", "connectType": "wifi"}, admin)
    dev = create("device", "Devices", {"mobileApplicationId": app, "deviceName": "Pad 1", "osVersion": "17", "pushToken": "tok-1"}, admin)
    check("push token stays hidden", "tok-1" not in json.dumps(call("GET", ODATA + "/Devices", token=admin)[1])
          and "tok-1" not in json.dumps(call("GET", API + "/devices", token=admin)[1]))
    cfg = expect("client configuration", 200, call("GET", API + "/client/" + dev, token=admin))
    check("client sees its settings", len(cfg["transmitConfigurations"]) == 1 and len(cfg["dataTables"]) == 1, cfg)

    x = create("transaction", "ClientTransactions", {"deviceId": dev, "transactionName": "EditOrder", "operation": "edit", "objectKey": "4711", "payload": '{"a":1}'}, admin)
    expect("fail", 200, action("FailTransaction", {"id": x, "errorMessage": "Order is locked"}, admin))
    check("statistics", call("GET", ODATA + "/Statistics", token=admin)[1]["failedTransactions"] == 1)
    inbox = expect("notifications", 200, call("GET", API + "/notifications", token=admin))
    check("failure is notified", any(n["kind"] == "transactionFailed" and not n["read"] for n in inbox["items"]), inbox)
    expect("read all", 200, call("POST", API + "/notifications/read", {}, admin))
    check("nothing unread", call("GET", API + "/notifications", token=admin)[1]["unread"] == 0)
    expect("dismiss", 200, call("DELETE", API + "/notifications/" + inbox["items"][0]["id"], token=admin))
    expect("retry", 200, action("RetryTransaction", {"id": x}, admin))
    expect("apply", 200, action("ApplyTransaction", {"id": x}, admin))
    expect("applied stays", 422, action("DiscardTransaction", {"id": x}, admin))

    m = create("push message", "PushMessages", {"applicationId": app, "title": "Hello", "body": "World"}, admin)
    expect("send", 200, action("SendPushMessage", {"id": m}, admin))
    check("gateway got the message", len(push) == 1 and push[0]["deviceToken"] == "tok-1" and push[0]["title"] == "Hello", push)

    hits = expect("search", 200, call("GET", API + "/search?q=order", token=admin))["hits"]
    check("central search", {"transactions", "metadata"} <= {h["type"] for h in hits}, hits)
    check("REST resource", call("GET", API + "/data-tables", token=admin)[1]["data"]["count"] == 1, call("GET", API + "/data-tables", token=admin))
    r = expect("REST create", 201, call("POST", API + "/transmit-configurations", {"applicationId": app, "name": "LTE"}, admin))
    expect("REST update", 200, call("PUT", API + "/transmit-configurations/" + r["data"]["id"], {"priority": 3}, admin))
    expect("REST delete", 200, call("DELETE", API + "/transmit-configurations/" + r["data"]["id"], token=admin))
    for q in ("$search=field", "$filter=" + urllib.parse.quote("name eq 'Field Service'")):
        check(q, len(call("GET", ODATA + "/MobileApplications?" + q, token=admin)[1]["value"]) == 1)
    return app


def test_tenants(admin, app):
    T = ODATA + "/Tenants"
    acme = {"id": "acme", "name": "Acme", "plan": "free", "maxApplications": 1, "contactEmail": "it@acme.example", "adminUser": "root", "adminPassword": "acme-first-pw1"}
    made = expect("onboard", 201, call("POST", T, acme, admin))
    check("no admin password in the answer", "acme-first-pw1" not in json.dumps(made))
    t = token_of("root", "acme-first-pw1", "acme")
    a = expect("first change", 200, call("POST", "/auth/password", {"currentPassword": "acme-first-pw1", "newPassword": "acme-second-pw2"}, t))["access_token"]
    check("isolated", call("GET", ODATA + "/MobileApplications", token=a)[1]["value"] == [])
    spoof = call("GET", ODATA + "/MobileApplications", token=a, headers={"X-Tenant-Id": "default", "X-User-Id": "admin"})
    check("tenant header is ignored", spoof[1]["value"] == [], spoof)
    check("tenant header is ignored by REST", app not in json.dumps(call("GET", API + "/mobile-applications", token=a, headers={"X-Tenant-Id": "default"})[1]))
    check("foreign key is not found", call("GET", ODATA + "/MobileApplications('%s')" % app, token=a)[0] == 404)
    check("search is isolated", call("GET", API + "/search?q=field", token=a)[1]["hits"] == [])
    moved = call("POST", ODATA + "/Users", {"id": "spy", "tenantId": "default", "roles": ["viewer"], "password": "spy-password-1"}, a)
    check("tenantId of the payload is ignored", moved[0] != 201 or moved[1]["tenantId"] == "acme", moved)
    check("only the provider manages tenants", call("GET", T, token=a)[0] == 403 and call("POST", T, dict(acme, id="x"), a)[0] == 403)
    create("first app", "MobileApplications", {"name": "A", "packageName": "a.b"}, a)
    expect("quota", 422, call("POST", ODATA + "/MobileApplications", {"name": "B", "packageName": "a.c"}, a))
    expect("suspend", 200, call("PATCH", T + "('acme')", {"status": "suspended"}, admin))
    check("suspended session", code(call("GET", ODATA + "/Devices", token=a)) == "TenantSuspended")
    check("suspended login", code(login("root", "acme-second-pw2", "acme")) == "TenantSuspended")
    expect("resume", 200, call("PATCH", T + "('acme')", {"status": "active"}, admin))
    check("active again", call("GET", ODATA + "/Devices", token=a)[0] == 200)
    expect("offboard", 204, call("DELETE", T + "('acme')", token=admin))
    check("sessions ended", call("GET", ODATA + "/Devices", token=a)[0] == 401)
    check("login gone", code(login("root", "acme-second-pw2", "acme")) == "InvalidCredentials")
    check("provider data untouched", call("GET", ODATA + "/MobileApplications('%s')" % app, token=admin)[0] == 200)


class PushGateway(http.server.BaseHTTPRequestHandler):
    received = []

    def do_POST(self):
        self.received.append(json.loads(self.rfile.read(int(self.headers["Content-Length"]))))
        self.send_response(200)
        self.end_headers()

    def log_message(self, *args):
        pass


class Server:
    """The service on a free port with its own data directory."""

    def __init__(self, data, **settings):
        self.data = data
        self.log = os.path.join(data, "server.log")
        self.env = dict(os.environ, AGENTRY_PORT=str(PORT), AGENTRY_HOST="127.0.0.1", AGENTRY_STORAGE="file", AGENTRY_DATA_DIR=data,
                        AGENTRY_AUTH_MODE="jwt", AGENTRY_JWT_SECRET="only-for-this-test-0123456789abcdef", AGENTRY_ADMIN_PASSWORD=ADMIN_PW,
                        AGENTRY_PASSWORD_ITERATIONS="20000", **settings)
        self.env.pop("VCAP_SERVICES", None)

    def start(self):
        with open(self.log, "a") as log:
            self.process = subprocess.Popen([SERVER], cwd=ROOT, env=self.env, stdout=log, stderr=log)
        for _ in range(100):
            try:
                if call("GET", "/auth/config")[0] == 200:
                    return
            except OSError:
                time.sleep(.1)
        sys.exit("server did not start:\n" + self.output())

    def stop(self):
        self.process.terminate()
        self.process.wait(10)

    def output(self):
        return open(self.log).read()

    def __enter__(self):
        self.start()
        return self

    def __exit__(self, *_):
        self.stop()
        if failures:
            print(self.output()[-1500:])


def finish():
    print("%d checks, %d failed" % (checks, failures))
    sys.exit(1 if failures else 0)


def main():
    gateway = http.server.ThreadingHTTPServer(("127.0.0.1", 0), PushGateway)
    threading.Thread(target=gateway.serve_forever, daemon=True).start()
    with tempfile.TemporaryDirectory() as data, \
            Server(data, AGENTRY_PUSH_GATEWAY_URL="http://127.0.0.1:%d/" % gateway.server_port) as server:
        admin = token_of("admin", ADMIN_PW)
        test_gate(admin)
        test_users(admin)
        app = test_agentry(admin, PushGateway.received)
        test_tenants(admin, app)
        server.stop()
        server.start()
        check("data and session survive a restart", call("GET", ODATA + "/MobileApplications('%s')" % app, token=admin)[0] == 200)
        check("secrets are not logged", ADMIN_PW not in server.output())
    finish()


if __name__ == "__main__":
    main()
