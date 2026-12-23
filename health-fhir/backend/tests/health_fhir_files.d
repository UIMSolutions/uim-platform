/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The file storage through the composition root: rights (Read, Write,
/// Manage), ownership of deletes, patient links, folders and usage, both
/// adapters and offboarding; the rights matrix helpers, the web console
/// (rights from the roles of now, CSRF, every page renders) and its texts
/// in English and German.
module backend.tests.health_fhir_files;

import std.algorithm : canFind;
import std.array : replicate;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import uim.platform.health_fhir;

@safe:

private HealthFhirContainer newContainer(IFileStorage files = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = "0123456789abcdef0123456789abcdef";
  o["passwordIterations"] = 1000;
  o["maxFileBytes"] = 1024;
  auto c = new HealthFhirContainer(loadHealthFhirConfig(o, "/nonexistent"), StorageSetup.init,
    new ManualClock(parseIsoTime("2026-06-01")), files);
  c.audit.log = false;
  c.bootstrapTenant("default");
  c.bootstrapTenant("t");
  return c;
}

private Caller as(string user, string[] scopes...) {
  return Caller.withScopes(user, normalizeScopes(scopes));
}

private StoredFile upload(HealthFhirContainer c, Caller who, string name, string content, string folder = "",
  string patientId = "", TenantId tenant = TenantId("t")) {
  UploadFileCommand u;
  u.tenantId = tenant;
  u.caller = who;
  u.fileName = name;
  u.folder = folder;
  u.patientId = patientId;
  u.content = cast(immutable(ubyte)[]) content;
  return c.ports.files.upload(u);
}

/// Upload, list, download and delete with the rights of the callers.
unittest {
  auto c = newContainer();
  auto t = TenantId("t");
  auto dana = as("dana", "Write");
  auto erik = as("erik", "Write");
  auto vic = as("vic", "Read");
  auto steward = as("steward", "Manage");
  with (c.ports) {
    InputOf!Patient i;
    i.family = "Lovelace";
    auto p = patients.create(createCommand(t, dana, "p1", i));
    assert(failsWith(HealthFhirErrorKind.forbidden, () { upload(c, vic, "a.txt", "note"); }), "Read may not upload");
    auto letter = upload(c, dana, "C:\\scans\\Letter.PDF", "%PDF-1.7", " /letters/2026/ ", p.id.value);
    assert(letter.name == "Letter.PDF" && letter.folder == "letters/2026" && letter.mimeType == "application/pdf");
    assert(letter.sha256.length == 64 && letter.uploadedBy == "dana" && letter.sizeBytes == 8);
    auto note = upload(c, erik, "note.txt", "follow-up");
    assert(note.mimeType == "text/plain");

    assert(failsWith(HealthFhirErrorKind.notFound, () { upload(c, dana, "x.txt", "x", "", "nope"); }), "unknown patient");
    assert(failsWith(HealthFhirErrorKind.invalid, () { upload(c, dana, "empty.txt", ""); }));
    assert(failsWith(HealthFhirErrorKind.invalid, () { upload(c, dana, "big.bin", "x".replicate(1025)); }), "maxFileBytes");
    assert(failsWith(HealthFhirErrorKind.invalid, () { upload(c, dana, "a.txt", "x", "../etc"); }));
    assert(failsWith(HealthFhirErrorKind.invalid, () { upload(c, dana, "a\xff.txt", "x"); }), "broken UTF-8");

    assert(files.list(t, vic).length == 2 && files.list(t, vic, "letters/2026").length == 1);
    assert(files.ofPatient(t, "p1", vic).length == 1 && files.ofPatient(t, "", vic).length == 0);
    assert(files.folders(t, vic) == ["letters/2026"]);
    assert(files.usage(t, vic) == [2L, 17L]);
    assert(cast(string) files.content(t, note.id, vic) == "follow-up");
    assert(files.list(TenantId("default"), steward).length == 0, "tenants are separated");
    assert(auditLog.list(t).canFind!(e => e.eventType == "file.downloaded" && e.category == LogCategory.files));

    assert(failsWith(HealthFhirErrorKind.forbidden, () { files.remove(t, note.id, dana); }), "not the uploader");
    assert(failsWith(HealthFhirErrorKind.forbidden, () { files.remove(t, note.id, vic); }));
    files.remove(t, note.id, erik);
    files.remove(t, letter.id, steward);
    assert(files.list(t, vic).length == 0);
    assert(failsWith(HealthFhirErrorKind.notFound, () { files.get(t, letter.id, vic); }));
  }
}

/// The filesystem adapter keeps files across containers; offboarding removes them.
unittest {
  auto dir = buildPath(tempDir, "hf-files-flow-" ~ newResourceId);
  scope (exit)
    if (exists(dir))
      rmdirRecurse(dir);
  auto c = newContainer(new FilesystemFileStorage(dir));
  auto admin = as("root", "Admin");
  TenantInput i;
  i.name = "Clinic";
  i.adminPassword = "clinic admin password";
  c.ports.tenants.create(createCommand(TenantId("default"), admin, "clinic", i));
  auto f = upload(c, as("dana", "Write"), "notes.md", "# Notes", "", "", TenantId("clinic"));

  // a new container (process restart) still finds the file
  auto again = newContainer(new FilesystemFileStorage(dir));
  assert(again.ports.files.get(TenantId("clinic"), f.id, as("vic", "Read")).name == "notes.md");
  c.ports.tenants.remove(TenantId("default"), TenantEntryId("clinic"), admin);
  assert(again.fileStorage.list(TenantId("clinic")).length == 0, "offboarded");
}

/// Rights matrix: granting adds the implied rights, revoking drops the implying ones.
unittest {
  auto c = newContainer();
  auto t = TenantId("t");
  auto admin = as("root", "Admin");
  with (c.ports) {
    auto r = roles.create(createCommand(t, admin, "auditor", RoleInput("Auditor", "", ["Read"])));
    r = roles.update(updateCommand(t, admin, "auditor", RoleInput("", "", grantScope(r.scopes, "Manage")), "scopes"));
    assert(r.scopes == ["Read", "Write", "Manage"]);
    assert(roles.update(updateCommand(t, admin, "auditor", RoleInput("", "", revokeScope(r.scopes, "Write")),
      "scopes")).scopes == ["Read"]);
  }
  assert(webText("de", "nav.rights") == "Rechtematrix" && webText("en", "nav.rights") == "Rights matrix");
  assert(webTextKeys("en") == webTextKeys("de"));
}

/// Web console: every page renders in both languages, rights come from the
/// roles of now (not from the token), a locked user and an expired htmx
/// request go to the login, POST needs the CSRF token.
unittest {
  import vibe.http.common : HTTPMethod;
  import vibe.http.router : URLRouter;
  import vibe.http.server : createTestHTTPServerRequest, createTestHTTPServerResponse, TestHTTPResponseMode;
  import vibe.inet.url : URL;
  import vibe.stream.memory : createMemoryOutputStream;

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
  seedDemoData(c.ports, tenant, root, parseIsoTime("2026-06-01"));
  auto patient = c.ports.patients.list(tenant, Caller.system)[0].id.value;
  upload(c, Caller.system("olivia"), "lab.pdf", "%PDF", "lab", patient, tenant);
  auto token = c.ports.users.issueToken(tenant, UserAccountId("olivia")).accessToken;
  auto router = new URLRouter;
  new WebConsoleController(c.ports, c.security).registerRoutes(router);

  struct Answer {
    int status;
    string location, htmx, body;
  }

  Answer call(string path, string session, bool htmx = false, HTTPMethod method = HTTPMethod.GET,
    string lang = "en") @trusted {
    auto req = createTestHTTPServerRequest(URL("http://localhost" ~ path), method);
    if (session.length)
      req.cookies[tokenCookie] = session;
    req.cookies[langCookie] = lang;
    if (htmx)
      req.headers["HX-Request"] = "true";
    auto output = createMemoryOutputStream();
    auto res = createTestHTTPServerResponse(output, null, TestHTTPResponseMode.bodyOnly);
    router.handleRequest(req, res);
    return Answer(res.statusCode, res.headers.get("Location", ""), res.headers.get("HX-Redirect", ""),
      cast(string) output.data.idup);
  }

  foreach (lang; ["en", "de"])
    foreach (path; ["/ui", "/ui/patients", "/ui/patients?q=a&active=1", "/ui/patients/" ~ patient, "/ui/encounters?open=1",
        "/ui/observations?flag=abnormal", "/ui/practitioners", "/ui/organizations", "/ui/medications", "/ui/files",
        "/ui/files?folder=lab", "/ui/users", "/ui/users/olivia", "/ui/roles", "/ui/roles/Viewer", "/ui/rights", "/ui/audit",
        "/ui/search?q=an", "/ui/panel/notifications"]) {
      auto a = call(path, token, false, HTTPMethod.GET, lang);
      assert(a.status == 200, path ~ " " ~ lang);
      assert(path.canFind("panel") || a.body.canFind(`id="left-sidebar"`) && a.body.canFind(`id="right-sidebar"`), path);
    }
  assert(call("/ui/patients", token, false, HTTPMethod.GET, "de").body.canFind("Patienten"));
  assert(call("/ui/patients?q=zzzz", token, true).body.canFind(webText("en", "common.empty")), "htmx gets the table only");
  assert(call("/ui/patients/" ~ patient, token).body.canFind("lab.pdf"), "documents of the patient");
  assert(call("/ui/search?q=an", token, true).body.canFind("dropdown-item"));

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
  assert(call("/ui/patients", token).status == 200);
  assert(!call("/ui/patients", token).body.canFind(webText("en", "patients.new")), "no create form without Write");
  change.locked = true;
  c.ports.users.updateUser(change);
  assert(call("/ui/patients", token).location == "/ui/login", "locked");
}
