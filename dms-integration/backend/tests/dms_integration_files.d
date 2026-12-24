/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The file storage through the composition root: rights (Read, Write,
/// Admin), ownership of deletes, document links, folders and usage, both
/// adapters and offboarding; the rights matrix helpers and the web console
/// texts in English and German.
module backend.tests.dms_integration_files;

import std.algorithm : canFind;
import std.array : replicate;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import uim.platform.dms_integration;

@safe:

private DmsContainer newContainer(IFileStorage files = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = "0123456789abcdef0123456789abcdef";
  o["passwordIterations"] = 1000;
  o["maxFileBytes"] = 1024;
  auto c = new DmsContainer(loadDmsConfig(o, "/nonexistent"), StorageSetup.init,
    new ManualClock(parseIsoTime("2026-06-01")), files);
  c.audit.log = false;
  c.bootstrapTenant("default");
  c.bootstrapTenant("t");
  return c;
}

private Caller as(string user, string[] scopes...) {
  return Caller.withScopes(user, normalizeScopes(scopes));
}

private StoredFile upload(DmsContainer c, Caller who, string name, string content, string folder = "",
  string documentId = "", TenantId tenant = TenantId("t")) {
  UploadFileCommand u;
  u.tenantId = tenant;
  u.caller = who;
  u.fileName = name;
  u.folder = folder;
  u.documentId = documentId;
  u.content = cast(immutable(ubyte)[]) content;
  return c.ports.files.upload(u);
}

/// Upload, list, download and delete with the rights of the callers.
unittest {
  auto c = newContainer();
  auto t = TenantId("t");
  auto dana = as("dana", "Manage");
  auto erik = as("erik", "Manage");
  auto vic = as("vic", "Read");
  auto root = as("root", "Admin");
  with (c.ports) {
    RepositoryInput r;
    r.name = "Corporate";
    repositories.create(createCommand(t, dana, "corp", r));
    DocumentInput i;
    i.name = "Specification";
    auto p = documents.create(createCommand(t, dana, "spec", i));
    assert(failsWith(DmsErrorKind.forbidden, () { upload(c, vic, "a.csv", "region,revenue"); }), "Read may not upload");
    auto spec = upload(c, dana, "C:\\specs\\Spec.PDF", "%PDF-1.7", " /docs/fi/ ", p.id.value);
    assert(spec.name == "Spec.PDF" && spec.folder == "docs/fi" && spec.mimeType == "application/pdf");
    assert(spec.sha256.length == 64 && spec.uploadedBy == "dana" && spec.sizeBytes == 8);
    auto src = upload(c, erik, "orders.proto", "message Order");
    assert(src.mimeType == "text/plain");

    assert(failsWith(DmsErrorKind.notFound, () { upload(c, dana, "x.txt", "x", "", "nope"); }), "unknown document");
    assert(failsWith(DmsErrorKind.invalid, () { upload(c, dana, "empty.txt", ""); }));
    assert(failsWith(DmsErrorKind.invalid, () { upload(c, dana, "big.bin", "x".replicate(1025)); }), "maxFileBytes");
    assert(failsWith(DmsErrorKind.invalid, () { upload(c, dana, "a.txt", "x", "../etc"); }));
    assert(failsWith(DmsErrorKind.invalid, () { upload(c, dana, "a\xff.txt", "x"); }), "broken UTF-8");

    assert(files.list(t, vic).length == 2 && files.list(t, vic, "docs/fi").length == 1);
    assert(files.list(t, vic, null, "spec").length == 1 && files.list(t, vic, null, "ORDER").length == 1);
    assert(files.list(t, vic, "docs/fi", "orders").length == 0, "folder and search term together");
    assert(files.folders(t, vic) == ["docs/fi"]);
    assert(files.usage(t, vic) == [2L, 21L]);
    assert(cast(string) files.content(t, src.id, vic) == "message Order");
    assert(files.list(TenantId("default"), root).length == 0, "tenants are separated");

    assert(failsWith(DmsErrorKind.forbidden, () { files.remove(t, src.id, dana); }), "not the uploader");
    files.remove(t, src.id, erik);
    files.remove(t, spec.id, root);
    assert(files.list(t, vic).length == 0);
    assert(failsWith(DmsErrorKind.notFound, () { files.get(t, spec.id, vic); }));
  }
}

/// The filesystem adapter keeps files across containers; offboarding removes them.
unittest {
  auto dir = buildPath(tempDir, "dms-files-flow-" ~ newResourceId);
  scope (exit)
    if (exists(dir))
      rmdirRecurse(dir);
  auto c = newContainer(new FilesystemFileStorage(dir));
  auto admin = as("root", "Admin");
  TenantInput i;
  i.name = "ACME";
  i.adminPassword = "acme admin password";
  c.ports.tenants.create(createCommand(TenantId("default"), admin, "acme", i));
  auto f = upload(c, as("dana", "Manage"), "notes.md", "# Notes", "", "", TenantId("acme"));

  // a new container (process restart) still finds the file
  auto again = newContainer(new FilesystemFileStorage(dir));
  assert(again.ports.files.get(TenantId("acme"), f.id, as("vic", "Read")).name == "notes.md");
  c.ports.tenants.remove(TenantId("default"), TenantEntryId("acme"), admin);
  assert(again.fileStorage.list(TenantId("acme")).length == 0, "offboarded");
}

/// Rights matrix: granting adds the implied rights, revoking drops the implying ones.
unittest {
  auto c = newContainer();
  auto t = TenantId("t");
  auto admin = as("root", "Admin");
  with (c.ports) {
    auto r = roles.create(createCommand(t, admin, "auditor", RoleInput("Auditor", "", ["Read"])));
    UpdateCommand!RoleInput u;
    u.tenantId = t;
    u.caller = admin;
    u.id = "auditor";
    u.changes.values.scopes = grantScope(r.scopes, "Manage");
    u.changes.set("scopes");
    r = roles.update(u);
    assert(r.scopes == ["Read", "Write", "Manage"]);
    u.changes.values.scopes = revokeScope(r.scopes, "Write");
    assert(roles.update(u).scopes == ["Read"]);
  }
  assert(webText("de", "nav.rights") == "Rechtematrix" && webText("en", "nav.rights") == "Rights matrix");
  assert(webTextKeys("en") == webTextKeys("de"));
}

/// Web console: rights come from the roles of now (not from the token), a
/// locked user and an expired htmx request go to the login, POST needs CSRF.
unittest {
  import vibe.http.common : HTTPMethod;
  import vibe.http.router : URLRouter;
  import vibe.http.server : createTestHTTPServerRequest, createTestHTTPServerResponse, TestHTTPResponseMode;
  import vibe.inet.url : URL;

  auto c = newContainer();
  auto tenant = TenantId("default");
  auto root = UserId("root");
  CreateUserRequest u;
  u.tenantId = tenant;
  u.actor = root;
  u.id = "olivia";
  u.password = "olivia password";
  u.roles = ["Administrator"];
  c.ports.users.createUser(u);
  u.id = "root";
  c.ports.users.createUser(u);
  auto token = c.ports.users.issueToken(tenant, UserAccountId("olivia")).accessToken;
  auto router = new URLRouter;
  new WebConsoleController(c.ports, c.security).registerRoutes(router);

  struct Answer {
    int status;
    string location, htmx;
  }

  Answer call(string path, string session, bool htmx = false, HTTPMethod method = HTTPMethod.GET) @trusted {
    auto req = createTestHTTPServerRequest(URL("http://localhost" ~ path), method);
    if (session.length)
      req.cookies[tokenCookie] = session;
    if (htmx)
      req.headers["HX-Request"] = "true";
    auto res = createTestHTTPServerResponse(null, null, TestHTTPResponseMode.bodyOnly);
    router.handleRequest(req, res);
    return Answer(res.statusCode, res.headers.get("Location", ""), res.headers.get("HX-Redirect", ""));
  }

  assert(call("/ui/users", token).status == 200);
  assert(call("/ui/users", "").location == "/ui/login");
  auto expired = call("/ui/panel/notifications", "", true);
  assert(expired.htmx == "/ui/login" && expired.location.length == 0, "no login page inside the sidebar");
  assert(call("/ui/demo-data", token, false, HTTPMethod.POST).status == 403, "CSRF token missing");

  UpdateUserRequest change;
  change.tenantId = tenant;
  change.actor = root;
  change.id = "olivia";
  change.roles = ["Viewer"];
  c.ports.users.updateUser(change);
  assert(call("/ui/users", token).status == 403, "the old token still says Admin");
  assert(call("/ui/documents", token).status == 200);
  change.locked = true;
  c.ports.users.updateUser(change);
  assert(call("/ui/documents", token).location == "/ui/login", "locked");
}
