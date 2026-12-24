/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Flows of the file storage (upload, download with checksum, folders,
/// search, rename, delete, scopes, limits, quota, tenant isolation and
/// offboarding, the file system storage) and of the role and right
/// management (rights matrix, switching rights, the web UI texts).
module backend.tests.datasphere_composer_files_flows;

import std.algorithm : canFind, map;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import uim.platform.datasphere_composer;

@safe:

private ComposerContainer filesContainer(Json[string] extra = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["passwordIterations"] = 1000;
  o["maxFileBytes"] = 4096;
  foreach (k, v; extra)
    o[k] = v;
  auto c = new ComposerContainer(loadComposerConfig(o, "/nonexistent"), StorageSetup.init,
    new ManualClock(parseIsoTime("2026-06-01")));
  c.audit.log = false;
  c.bootstrapTenant("t");
  return c;
}

private Caller as(string user, string[] scopes...) {
  return Caller.withScopes(user, normalizeScopes(scopes));
}

private UploadFileRequest uploadOf(string tenant, Caller caller, string name, string content, string folder = "") {
  UploadFileRequest r;
  r.tenantId = TenantId(tenant);
  r.caller = caller;
  r.name = name;
  r.folder = folder;
  r.content = cast(const(ubyte)[]) content;
  return r;
}

/// Upload, download, list, folders, search, rename, delete; audited.
unittest {
  auto c = filesContainer();
  auto t = TenantId("t");
  auto modeler = as("mo", "Configure");
  auto viewer = as("vi", "Read");
  with (c.ports) {
    assert(c.fileContents.kind == "memory", "auto follows the memory document store");
    auto f = files.upload(uploadOf("t", modeler, `C:\Users\mo\customers.csv`, "id;name\n1;Ada\n", "/imports//2026/"));
    assert(f.name == "customers.csv" && f.folder == "imports/2026" && f.size == 14);
    assert(f.contentType == "text/csv; charset=utf-8" && f.checksum == contentChecksum(cast(const(ubyte)[]) "id;name\n1;Ada\n"));
    auto d = files.download(t, f.id, viewer);
    assert(cast(string) d.content == "id;name\n1;Ada\n" && d.file.name == "customers.csv");

    files.upload(uploadOf("t", modeler, "readme.md", "# Mapping", ""));
    auto img = uploadOf("t", modeler, "logo.png", "PNG", "assets");
    img.description = "Company logo";
    files.upload(img);
    assert(files.list(t, viewer).map!(x => x.name).array == ["logo.png", "readme.md", "customers.csv"], "newest first");
    assert(files.list(t, viewer, "imports").length == 1 && files.list(t, viewer, "imports/2026").length == 1);
    assert(files.list(t, viewer, "", "LOGO").length == 1 && files.list(t, viewer, "", "company").length == 1);
    assert(files.folders(t, viewer) == ["assets", "imports", "imports/2026"]);
    auto u = files.usage(t, viewer);
    assert(u.files == 3 && u.bytes == 14 + 9 + 3 && u.maxFileBytes == 4096);

    UpdateFileRequest r;
    r.tenantId = t;
    r.caller = modeler;
    r.id = f.id.value;
    r.name = "customers-2026.csv";
    r.folder = "archive";
    auto changed = files.update(r);
    assert(changed.name == "customers-2026.csv" && changed.folder == "archive" && changed.updatedBy.value == "mo");
    r.name = "../evil";
    assert(failsWith(ComposerErrorKind.invalid, () { files.update(r); }));

    files.remove(t, f.id, modeler);
    assert(failsWith(ComposerErrorKind.notFound, () { files.get(t, f.id, viewer); }));
    assert(!c.fileContents.exists(t, f.id.value), "the content goes with the file");
    foreach (type; ["file.created", "file.updated", "file.deleted"])
      assert(c.audit.types.canFind(type), type);
  }
}

/// Scopes, validation, size limit, quota, damaged content.
unittest {
  Json[string] o;
  o["fileQuotaBytes"] = 6000;
  auto c = filesContainer(o);
  auto t = TenantId("t");
  auto modeler = as("mo", "Configure");
  with (c.ports) {
    assert(failsWith(ComposerErrorKind.forbidden, () { files.upload(uploadOf("t", as("vi", "Read"), "a.txt", "x")); }));
    assert(failsWith(ComposerErrorKind.forbidden, () { files.list(t, as("nobody")); }));
    assert(failsWith(ComposerErrorKind.invalid, () { files.upload(uploadOf("t", modeler, "a.txt", "")); }), "empty");
    assert(failsWith(ComposerErrorKind.invalid, () { files.upload(uploadOf("t", modeler, "..", "x")); }), "name");
    assert(failsWith(ComposerErrorKind.invalid, () { files.upload(uploadOf("t", modeler, "a.txt", "x", "a/../b")); }));
    char[] big = new char[](4097);
    big[] = 'x';
    assert(failsWith(ComposerErrorKind.invalid, () { files.upload(uploadOf("t", modeler, "big.bin", big.idup)); }), "maxFileBytes");
    auto almost = big[0 .. 4000].idup;
    files.upload(uploadOf("t", modeler, "one.bin", almost));
    assert(failsWith(ComposerErrorKind.ruleViolation, () { files.upload(uploadOf("t", modeler, "two.bin", almost)); }), "quota");
    auto id = files.upload(uploadOf("t", modeler, "small.txt", "hello")).id;
    auto dup = uploadOf("t", modeler, "again.txt", "x");
    dup.id = id.value;
    assert(failsWith(ComposerErrorKind.conflict, () { files.upload(dup); }));
    c.fileContents.put(t, id.value, cast(const(ubyte)[]) "HELLO"); // changed behind the service's back
    assert(failsWith(ComposerErrorKind.ruleViolation, () { files.download(t, id, modeler); }), "checksum");
  }
}

/// Tenants are isolated; offboarding removes metadata and content.
unittest {
  auto c = filesContainer();
  c.bootstrapTenant("default");
  auto admin = as("root", "Admin");
  with (c.ports) {
    TenantInput i;
    i.name = "ACME";
    i.plan = "free";
    i.adminPassword = "acme admin password";
    tenants.create(createCommand(TenantId("default"), admin, "acme", i));
    auto acme = TenantId("acme");
    auto f = files.upload(uploadOf("acme", Caller.system, "a.txt", "acme data"));
    assert(failsWith(ComposerErrorKind.notFound, () { files.get(TenantId("t"), f.id, Caller.system); }));
    assert(c.fileContents.exists(acme, f.id.value));
    tenants.remove(TenantId("default"), TenantEntryId("acme"), admin);
    assert(files.list(acme, Caller.system).length == 0 && !c.fileContents.exists(acme, f.id.value));
  }
}

/// The file system storage keeps the content across containers.
unittest {
  auto dir = buildPath(tempDir, "dc-files-flow-" ~ newResourceId());
  auto data = buildPath(dir, "store.json");
  scope (exit)
    () @trusted { if (exists(dir)) rmdirRecurse(dir); }();
  Json[string] o;
  o["storage"] = "file";
  o["dataFile"] = data;
  o["fileDir"] = buildPath(dir, "files");
  o["secretKeyFile"] = buildPath(dir, "key");
  StoredFileId id;
  {
    auto c = filesContainer(o);
    assert(c.fileContents.kind == "filesystem");
    id = c.ports.files.upload(uploadOf("t", Caller.system, "notes.txt", "persisted")).id;
    assert(exists(buildPath(dir, "files", "t", id.value)));
  }
  auto again = filesContainer(o);
  assert(cast(string) again.ports.files.download(TenantId("t"), id, Caller.system).content == "persisted");
}

/// Role and right management: switching rights through the roles use case.
unittest {
  auto c = filesContainer();
  auto t = TenantId("t");
  auto admin = Caller.system;
  with (c.ports) {
    CreateCommand!RoleInput create;
    create.tenantId = t;
    create.caller = admin;
    create.id = "auditor";
    create.input.values.name = "Auditor";
    create.input.values.scopes = ["Read"];
    create.input.set("name").set("scopes");
    auto role = roles.create(create);
    assert(rightStates(role.scopes)["Read"] == RightState.granted);

    UpdateCommand!RoleInput grant;
    grant.tenantId = t;
    grant.caller = admin;
    grant.id = "auditor";
    grant.changes.values.scopes = toggleRight(role.scopes, configureScope, true);
    grant.changes.set("scopes");
    role = roles.update(grant);
    assert(role.scopes == ["Read", "Compose", "Configure"]);
    auto states = rightStates(role.scopes);
    assert(states["Configure"] == RightState.granted && states["Compose"] == RightState.implied);

    grant.changes.values.scopes = toggleRight(role.scopes, readScope, false);
    assert(failsWith(ComposerErrorKind.invalid, () { roles.update(grant); }), "a role keeps at least one right");

    UpdateCommand!RoleInput adminRole;
    adminRole.tenantId = t;
    adminRole.caller = admin;
    adminRole.id = administratorRole;
    adminRole.changes.values.scopes = toggleRight(knownScopes, adminScope, false);
    adminRole.changes.set("scopes");
    assert(failsWith(ComposerErrorKind.ruleViolation, () { roles.update(adminRole); }), "Administrator keeps every right");
  }
  assert(rightLabel("de", "Configure") == "Konfigurieren" && rightDescription("en", "Admin").canFind("roles"));
  assert(uiTextKeys("en") == uiTextKeys("de"));
}
