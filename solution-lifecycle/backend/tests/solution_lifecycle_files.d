/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The file storage through the composition root: rights (Read, Deploy,
/// Manage), ownership of deletes, archive links and checksums, folders and usage, both
/// adapters and offboarding; the rights matrix helpers and the web console
/// texts in English and German.
module backend.tests.solution_lifecycle_files;

import std.algorithm : canFind;
import std.array : replicate;
import std.conv : to;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import uim.platform.solution_lifecycle;

@safe:

private SolutionLifecycleContainer newContainer(IFileStorage files = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = "0123456789abcdef0123456789abcdef";
  o["passwordIterations"] = 1000;
  o["maxFileBytes"] = 1024;
  auto c = new SolutionLifecycleContainer(loadSolutionLifecycleConfig(o, "/nonexistent"), StorageSetup.init,
    new ManualClock(parseIsoTime("2026-06-01")), null, files);
  c.audit.log = false;
  c.bootstrapTenant("default");
  c.bootstrapTenant("t");
  return c;
}

private Caller as(string user, string[] scopes...) {
  return Caller.withScopes(user, normalizeScopes(scopes));
}

private StoredFile upload(SolutionLifecycleContainer c, Caller who, string name, string content, string folder = "",
  string archiveId = "", TenantId tenant = TenantId("t")) {
  UploadFileCommand u;
  u.tenantId = tenant;
  u.caller = who;
  u.fileName = name;
  u.folder = folder;
  u.archiveId = archiveId;
  u.content = cast(immutable(ubyte)[]) content;
  return c.ports.files.upload(u);
}

/// Upload, list, download and delete with the rights of the callers.
unittest {
  auto c = newContainer();
  auto t = TenantId("t");
  auto dana = as("dana", "Deploy");
  auto erik = as("erik", "Deploy");
  auto vic = as("vic", "Read");
  auto max = as("max", "Manage");
  with (c.ports) {
    ArchiveInput i;
    i.mtaId = "shop";
    i.mtaVersion = "1.0.0";
    auto a = archives.create(createCommand(t, dana, "a1", i));
    assert(failsWith(SolutionLifecycleErrorKind.forbidden, () { upload(c, vic, "a.json", "{}"); }), "Read may not upload");
    auto doc = upload(c, dana, "C:\\docs\\Notes.PDF", "%PDF-1.7", " /docs/shop/ ", a.id.value);
    assert(doc.name == "Notes.PDF" && doc.folder == "docs/shop" && doc.mimeType == "application/pdf");
    assert(doc.sha256.length == 64 && doc.uploadedBy == "dana" && doc.sizeBytes == 8);
    auto ext = upload(c, erik, "dev.mtaext", "ID: shop.dev");
    assert(ext.mimeType == "application/yaml");

    assert(failsWith(SolutionLifecycleErrorKind.notFound, () { upload(c, dana, "x.txt", "x", "", "nope"); }), "unknown archive");
    assert(failsWith(SolutionLifecycleErrorKind.invalid, () { upload(c, dana, "empty.txt", ""); }));
    assert(failsWith(SolutionLifecycleErrorKind.invalid, () { upload(c, dana, "big.bin", "x".replicate(1025)); }), "maxFileBytes");
    assert(failsWith(SolutionLifecycleErrorKind.invalid, () { upload(c, dana, "a.txt", "x", "../etc"); }));
    assert(failsWith(SolutionLifecycleErrorKind.invalid, () { upload(c, dana, "a\xff.txt", "x"); }), "broken UTF-8");

    assert(files.list(t, vic).length == 2 && files.list(t, vic, "docs/shop").length == 1);
    assert(files.folders(t, vic) == ["docs/shop"]);
    assert(files.usage(t, vic) == [2L, 20L]);
    assert(cast(string) files.content(t, ext.id, vic) == "ID: shop.dev");
    assert(files.list(TenantId("default"), max).length == 0, "tenants are separated");

    assert(failsWith(SolutionLifecycleErrorKind.forbidden, () { files.remove(t, ext.id, dana); }), "not the uploader");
    assert(failsWith(SolutionLifecycleErrorKind.forbidden, () { files.remove(t, ext.id, vic); }));
    files.remove(t, ext.id, erik);
    files.remove(t, doc.id, max);
    assert(files.list(t, vic).length == 0);
    assert(failsWith(SolutionLifecycleErrorKind.notFound, () { files.get(t, doc.id, vic); }));
  }
}

/// An .mtar assigned to an archive must have the checksum of the archive.
unittest {
  auto c = newContainer();
  auto dana = as("dana", "Deploy");
  auto probe = upload(c, dana, "shop.mtar", "the archive");
  ArchiveInput i;
  i.mtaId = "shop";
  i.mtaVersion = "1.0.0";
  i.checksum = probe.sha256;
  c.ports.archives.create(createCommand(TenantId("t"), dana, "a1", i));
  assert(upload(c, dana, "shop.mtar", "the archive", "", "a1").archiveId == "a1");
  assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { upload(c, dana, "shop.mtar", "another", "", "a1"); }));
  assert(upload(c, dana, "readme.md", "another", "", "a1").archiveId == "a1", "documents have their own checksum");
}

/// The filesystem adapter keeps files across containers; offboarding removes them.
unittest {
  auto dir = buildPath(tempDir, "slm-files-flow-" ~ newResourceId);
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
    assert(r.scopes == ["Read", "Deploy", "Manage"]);
    u.changes.values.scopes = revokeScope(r.scopes, "Deploy");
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
  assert(call("/ui/solutions", token).status == 200);
  change.locked = true;
  c.ports.users.updateUser(change);
  assert(call("/ui/solutions", token).location == "/ui/login", "locked");
}

/// Every page renders with demo content, in both languages.
unittest {
  import vibe.http.common : HTTPMethod;
  import vibe.http.router : URLRouter;
  import vibe.http.server : createTestHTTPServerRequest, createTestHTTPServerResponse, TestHTTPResponseMode;
  import vibe.inet.url : URL;
  import vibe.stream.memory : createMemoryOutputStream;

  Json[string] o;
  o["storage"] = "memory";
  auto c = new SolutionLifecycleContainer(loadSolutionLifecycleConfig(o, "/nonexistent"));
  c.audit.log = false;
  c.bootstrapTenant("default");
  auto t = TenantId("default");
  seedDemoData(c.ports, t, UserId("max"));
  auto router = new URLRouter;
  new WebConsoleController(c.ports, c.security).registerRoutes(router);

  string page(string path, string language) @trusted {
    auto req = createTestHTTPServerRequest(URL("http://localhost" ~ path), HTTPMethod.GET);
    req.cookies[langCookie] = language;
    auto sink = createMemoryOutputStream();
    auto res = createTestHTTPServerResponse(sink, null, TestHTTPResponseMode.bodyOnly);
    router.handleRequest(req, res);
    assert(res.statusCode == 200, path ~ " " ~ res.statusCode.to!string);
    return (cast(string) sink.data).idup;
  }

  auto system = Caller.system;
  auto solution = c.ports.solutions.listSolutions(t, system)[0].id.value;
  auto operation = c.ports.operations.list(t, system)[0].id.value;
  foreach (path; ["", "/archives", "/archives/shop-1.1.0", "/solutions", "/solutions/" ~ solution, "/operations",
      "/operations/" ~ operation, "/subscriptions", "/files", "/users", "/roles", "/roles/Deployer", "/rights", "/audit"]) {
    auto en = page("/ui" ~ path, "en");
    auto de = page("/ui" ~ path, "de");
    assert(en.canFind(`<html lang="en">`) && de.canFind(`<html lang="de">`), path);
    assert(en.canFind("left-sidebar") && en.canFind("right-sidebar") && en.canFind("Your rights") && de.canFind("Ihre Rechte"), path);
  }
}
