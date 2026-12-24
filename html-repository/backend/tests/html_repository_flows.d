/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: app hosts (size limits,
/// suspension), applications and versions (state machine, immutability,
/// copy, archive), file and ZIP upload, deploy / rollback / undeploy with
/// the history, routes and the content delivery (ETag, SPA fallback, cache,
/// private content), tenants (onboarding, plan quotas, suspension,
/// offboarding), the scopes (Read / Deploy / Manage / Admin), the built-in
/// login (users, roles, profile, password, locks), the OData engine with
/// scope enforcement, notifications, the central search, demo content,
/// housekeeping and every storage backend (MongoDB only with
/// HTML_REPOSITORY_TEST_MONGO_URI).
module backend.tests.html_repository_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.zip : ArchiveMember, ZipArchive;
import std.uuid : randomUUID;
import uim.platform.html_repository;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private HtmlRepositoryContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new HtmlRepositoryContainer(loadHtmlRepositoryConfig(o, "/nonexistent"), storage,
    clock !is null ? clock : new ManualClock(parseIsoTime("2026-06-01")));
  c.audit.log = false;
  c.bootstrapTenant("t");
  return c;
}

private TenantId t() {
  return TenantId("t");
}

private Caller as(string user, string[] scopes...) {
  return Caller.withScopes(user, normalizeScopes(scopes));
}

private auto system() {
  return Caller.system;
}

private AppHostInput host(string name, long sizeLimitMb = 100) {
  AppHostInput i;
  i.name = name;
  i.sizeLimitMb = sizeLimitMb;
  return i;
}

private AppInput app(string hostId, string name, string visibility = "private") {
  AppInput i;
  i.appHostId = hostId;
  i.name = name;
  i.visibility = visibility;
  return i;
}

private VersionInput ver(string appId, string code) {
  VersionInput i;
  i.appId = appId;
  i.versionCode = code;
  return i;
}

private RouteInput route(string name, string source, string appId, string auth = "xsuaa") {
  RouteInput i;
  i.name = name;
  i.source = source;
  i.appId = appId;
  i.authenticationType = auth;
  return i;
}

private UploadFileRequest uploadOf(TenantId tenant, Caller caller, string versionId, string path, string content) {
  UploadFileRequest r;
  r.tenantId = tenant;
  r.caller = caller;
  r.versionId = versionId;
  r.path = path;
  r.content = cast(const(ubyte)[]) content;
  return r;
}

private DeployRequest deployOf(string appId, string versionId, Caller caller, TenantId tenant = TenantId("t")) {
  return DeployRequest(tenant, caller, appId, versionId, "");
}

private ContentRequest contentOf(string path, Caller caller = Caller.system, bool authenticated = true,
  string ifNoneMatch = "") {
  return ContentRequest(TenantId("t"), caller, authenticated, path, ifNoneMatch);
}

private string text(const ContentResponse r) {
  return cast(string) r.content.idup;
}

/// A ZIP archive of path → content.
private const(ubyte)[] zipOf(string[string] files) @trusted {
  auto zip = new ZipArchive;
  foreach (path, content; files) {
    auto m = new ArchiveMember;
    m.name = path;
    m.expandedData(cast(ubyte[]) content.dup);
    zip.addMember(m);
  }
  return cast(const(ubyte)[]) zip.build();
}

/// Host, application, two versions, deploy, update, rollback, undeploy and delete — on any storage.
private void repositoryFlow(HtmlRepositoryContainer c) {
  auto dev = as("dev", "Deploy");
  auto ops = as("ops", "Manage");
  with (c.ports) {
    auto h = hosts.create(createCommand(t, ops, "prod", host("production")));
    assert(h.isActive && h.sizeLimitMb == 100);
    auto a = apps.create(createCommand(t, dev, "orders", app("prod", "orders")));
    assert(a.status == AppStatus.draft && !a.isDeployed);
    auto v1 = versions.create(createCommand(t, dev, "v1", ver("orders", "1.0.0")));
    assert(v1.isEditable && v1.entryPoint == "index.html" && v1.appHostId == h.id);
    assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { apps.deploy(deployOf("orders", "v1", dev)); }), "empty");
    files.upload(uploadOf(t, dev, "v1", "index.html", "<h1>v1</h1>"));
    files.upload(uploadOf(t, dev, "v1", "/css//app.css", "body{}"));
    assert(versions.get(t, v1.id, system).fileCount == 2 && versions.get(t, v1.id, system).totalBytes == 17);

    auto d1 = apps.deploy(deployOf("orders", "v1", dev));
    assert(d1.succeeded && d1.operation == DeploymentOperation.deploy && d1.versionCode == "1.0.0");
    a = apps.get(t, a.id, system);
    assert(a.isDeployed && a.activeVersionCode == "1.0.0" && a.activeVersionId == v1.id);
    assert(versions.get(t, v1.id, system).isActive);
    assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { files.upload(uploadOf(t, dev, "v1", "x.js", "1")); }),
      "released versions are immutable");
    assert(text(content.byApp(contentOf("css/app.css"), "orders")) == "body{}");

    // a copy is a new draft
    auto v2 = versions.copy(t, v1.id, "1.1.0", dev);
    assert(v2.isEditable && v2.fileCount == 2);
    assert(failsWith(HtmlRepositoryErrorKind.conflict, () { versions.copy(t, v1.id, "1.1.0", dev); }), "unique version code");
    files.upload(uploadOf(t, dev, v2.id.value, "index.html", "<h1>v2</h1>"));
    auto d2 = apps.deploy(deployOf("orders", v2.id.value, dev));
    assert(d2.previousVersionCode == "1.0.0" && d2.versionCode == "1.1.0");
    assert(versions.get(t, v1.id, system).status == VersionStatus.deprecated_);
    assert(text(content.byApp(contentOf(""), "orders")) == "<h1>v2</h1>");

    // rollback to 1.0.0
    auto d3 = apps.deploy(deployOf("orders", "v1", dev));
    assert(d3.operation == DeploymentOperation.rollback && apps.get(t, a.id, system).activeVersionCode == "1.0.0");
    assert(text(content.byApp(contentOf("index.html"), "orders")) == "<h1>v1</h1>");

    assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { apps.remove(t, a.id, dev); }), "deployed");
    auto d4 = apps.undeploy(t, a.id, "retired", dev);
    assert(d4.operation == DeploymentOperation.undeploy && !apps.get(t, a.id, system).isDeployed);
    assert(failsWith(HtmlRepositoryErrorKind.notFound, () { content.byApp(contentOf("index.html"), "orders"); }));
    auto history = deployments.list(t, system, "orders");
    assert(history.length == 5 && history.count!(x => !x.succeeded) == 1, history.length.to!string); // the empty version failed
    try {
      hosts.remove(t, h.id, ops);
      assert(false, "the host has apps");
    } catch (HtmlRepositoryException e)
      assert(e.kind == HtmlRepositoryErrorKind.ruleViolation, e.kind.to!string ~ " " ~ e.msg);
    apps.remove(t, a.id, dev);
    assert(versions.list(t, system).length == 0 && files.list(t, system).length == 0, "cascade");
    hosts.remove(t, h.id, ops);
  }
}

unittest {
  auto c = newContainer();
  repositoryFlow(c);
  foreach (e; ["host.created", "app.created", "version.created", "file.uploaded", "app.deployed", "app.undeployed",
      "app.deleted"])
    assert(c.audit.types.canFind(e), e ~ " in " ~ c.audit.types.to!string);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-html-repository-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  repositoryFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  auto sqlite = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  repositoryFlow(sqlite);
  sqlite.ports.hosts.create(createCommand(t, system, "kept", host("kept")));
  // a second process (CLI next to the server) sees the same data
  auto other = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  assert(other.ports.hosts.list(t, system).length == 1);

  auto mongoUri = () @trusted { return environment.get("HTML_REPOSITORY_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_html_repository_test_" ~ randomUUID.toString[0 .. 8];
    repositoryFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
    mongoContentFlow(mongoUri, db);
  }
}

/// Rules: names, version codes, paths, the version state machine, size limits and suspended hosts.
unittest {
  auto c = newContainer();
  auto dev = as("dev", "Deploy"), ops = as("ops", "Manage");
  with (c.ports) {
    hosts.create(createCommand(t, ops, "small", host("small", 1)));
    apps.create(createCommand(t, dev, "a", app("small", "orders")));
    assert(failsWith(HtmlRepositoryErrorKind.conflict, () { apps.create(createCommand(t, dev, "b", app("small", "orders"))); }));
    assert(failsWith(HtmlRepositoryErrorKind.invalid, () { apps.create(createCommand(t, dev, "c", app("small", "Bad Name!"))); }));
    assert(failsWith(HtmlRepositoryErrorKind.invalid, () { versions.create(createCommand(t, dev, "v", ver("a", "1.0"))); }),
      "semantic versions only");
    versions.create(createCommand(t, dev, "v", ver("a", "1.0.0")));
    assert(failsWith(HtmlRepositoryErrorKind.conflict, () { versions.create(createCommand(t, dev, "w", ver("a", "1.0.0"))); }));
    assert(failsWith(HtmlRepositoryErrorKind.invalid, () { files.upload(uploadOf(t, dev, "v", "../etc/passwd", "x")); }));
    files.upload(uploadOf(t, dev, "v", "index.html", "x"));
    files.upload(uploadOf(t, dev, "v", "empty.txt", ""));
    auto big = new char[1024 * 1024];
    big[] = 'x';
    assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () {
        files.upload(uploadOf(t, dev, "v", "big.bin", big.idup));
      }), "host size limit");

    // without index.html no deploy
    VersionInput noEntry = ver("a", "2.0.0");
    noEntry.entryPoint = "main.html";
    versions.create(createCommand(t, dev, "v2", noEntry));
    files.upload(uploadOf(t, dev, "v2", "index.html", "x"));
    auto failed = () {
      try
        apps.deploy(deployOf("a", "v2", dev));
      catch (HtmlRepositoryException e)
        return e.msg.length > 0 || e.kind == HtmlRepositoryErrorKind.ruleViolation;
      return false;
    }();
    assert(failed, "the entry point is missing");
    assert(deployments.list(t, system).any!(d => !d.succeeded), "failed deployments are recorded");

    // state machine: archive a draft, an archived version is final
    auto archived = versions.archive(t, AppVersionId("v2"), dev);
    assert(archived.status == VersionStatus.archived);
    assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { apps.deploy(deployOf("a", "v2", dev)); }));
    apps.deploy(deployOf("a", "v", dev));
    assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { versions.archive(t, AppVersionId("v"), dev); }),
      "the active version stays");

    // suspension: no deploys, no content
    assert(failsWith(HtmlRepositoryErrorKind.forbidden, () { hosts.suspend(t, AppHostId("small"), "", dev); }));
    hosts.suspend(t, AppHostId("small"), "maintenance", ops);
    assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { hosts.suspend(t, AppHostId("small"), "", ops); }));
    assert(failsWith(HtmlRepositoryErrorKind.notFound, () { content.byApp(contentOf("index.html"), "orders"); }));
    versions.create(createCommand(t, dev, "v3", ver("a", "3.0.0")));
    files.upload(uploadOf(t, dev, "v3", "index.html", "3"));
    assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { apps.deploy(deployOf("a", "v3", dev)); }));
    auto resumed = hosts.resume(t, AppHostId("small"), ops);
    assert(resumed.isActive && resumed.statusMessage == "");
    assert(text(content.byApp(contentOf("index.html"), "orders")) == "x");
  }
}

/// File contents in MongoDB: several chunks, replace, a second instance, delete, offboarding.
private void mongoContentFlow(string uri, string db) {
  auto options = StorageOptions("mongodb", "", "", uri, db);
  auto store = createFileContentStore("auto", "mongodb", "", options);
  assert(cast(MongoFileContentStore) store !is null, "contents live next to the metadata");
  auto big = new ubyte[](MongoFileContentStore.chunkBytes * 2 + 123);
  foreach (i, ref b; big)
    b = cast(ubyte)(i * 31 + i / 251);
  store.write(t, "big", big);
  auto other = createFileContentStore("mongodb", "sqlite", "", options);
  assert(other.read(t, "big") == big, "another instance reads the same bytes");
  other.write(t, "big", big[0 .. 10]);
  assert(store.read(t, "big") == big[0 .. 10]);
  store.write(t, "empty", null);
  assert(store.exists(t, "empty") && store.read(t, "empty").length == 0);
  assert(store.read(t, "nope") is null && !store.remove(t, "nope"));
  store.write(TenantId("t2"), "big", big);
  assert(store.remove(t, "big") && !store.exists(t, "big"));
  assert(store.purgeTenant(t) == 1 && store.read(TenantId("t2"), "big") == big);
  assert(store.purgeTenant(TenantId("t2")) == 1);
  assert(failsWith(HtmlRepositoryErrorKind.invalid, () { store.write(t, "../x", big); }));
}

/// ZIP upload: the common top folder is stripped, folders and system files are skipped.
unittest {
  auto c = newContainer();
  auto dev = as("dev", "Deploy");
  with (c.ports) {
    hosts.create(createCommand(t, system, "h", host("h")));
    apps.create(createCommand(t, dev, "a", app("h", "shop")));
    versions.create(createCommand(t, dev, "v", ver("a", "1.0.0")));
    UploadArchiveRequest r;
    r.tenantId = t;
    r.caller = dev;
    r.versionId = "v";
    r.content = zipOf(["dist/index.html": "<html/>", "dist/js/app.js": "run()", "dist/.DS_Store": "x",
        "__MACOSX/dist/._index.html": "x"]);
    auto result = files.uploadArchive(r);
    assert(result.files == 2 && result.strippedRoot == "dist" && result.bytes == 12, result.to!string);
    assert(files.list(t, system, "v").map!(f => f.path).array.sort.array == ["index.html", "js/app.js"]);
    r.content = cast(const(ubyte)[]) "no zip";
    assert(failsWith(HtmlRepositoryErrorKind.invalid, () { files.uploadArchive(r); }));
    r.content = zipOf(["index.html": "<html>2</html>"]);
    assert(files.uploadArchive(r).replaced == 1);
    assert(versions.get(t, AppVersionId("v"), system).fileCount == 2);
  }
}

/// Routes and the content delivery: longest match, private content, ETag, SPA fallback and the cache.
unittest {
  auto c = newContainer();
  auto dev = as("dev", "Deploy"), ops = as("ops", "Manage");
  with (c.ports) {
    hosts.create(createCommand(t, ops, "h", host("h")));
    apps.create(createCommand(t, dev, "home", app("h", "home", "public")));
    apps.create(createCommand(t, dev, "orders", app("h", "orders")));
    versions.create(createCommand(t, dev, "home1", ver("home", "1.0.0")));
    versions.create(createCommand(t, dev, "orders1", ver("orders", "1.0.0")));
    files.upload(uploadOf(t, dev, "home1", "index.html", "home"));
    files.upload(uploadOf(t, dev, "orders1", "index.html", "orders"));
    files.upload(uploadOf(t, dev, "orders1", "js/app.js", "app()"));
    apps.deploy(deployOf("home", "home1", dev));

    routes.create(createCommand(t, ops, "root", route("root", "/", "home", "none")));
    routes.create(createCommand(t, ops, "orders", route("orders", "/orders", "orders")));
    assert(failsWith(HtmlRepositoryErrorKind.conflict, () { routes.create(createCommand(t, ops, "o2", route("o2", "/orders", "orders"))); }));
    assert(failsWith(HtmlRepositoryErrorKind.invalid, () { routes.create(createCommand(t, ops, "bad", route("bad", "/a/../orders", "orders"))); }));
    assert(failsWith(HtmlRepositoryErrorKind.forbidden, () { routes.create(createCommand(t, dev, "x", route("x", "/x", "home"))); }));

    auto res = routes.resolve(t, "/orders/js/app.js", system);
    assert(!res.found && res.routeName == "orders", "orders is not deployed yet: " ~ res.to!string);
    assert(notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "routeBroken"));
    apps.deploy(deployOf("orders", "orders1", dev));
    res = routes.resolve(t, "/orders/js/app.js", system);
    assert(res.found && res.appName == "orders" && res.filePath == "js/app.js", res.to!string);
    assert(routes.resolve(t, "/about", system).appName == "home");

    // anonymous: public app via the root route; private content needs a token
    auto anon = Caller.init;
    assert(text(content.byRoute(contentOf("/", anon, false))) == "home");
    assert(failsWith(HtmlRepositoryErrorKind.unauthorized, () { content.byRoute(contentOf("/orders/", anon, false)); }));
    assert(failsWith(HtmlRepositoryErrorKind.forbidden, () { content.byRoute(contentOf("/orders/", Caller.init, true)); }));
    auto first = content.byRoute(contentOf("/orders/js/app.js", as("vic", "Read")));
    assert(text(first) == "app()" && first.contentType.startsWith("application/javascript") || first.contentType.startsWith("text/javascript"),
      first.contentType);
    assert(!first.fromCache && first.etag.length > 2);
    auto again = content.byRoute(contentOf("/orders/js/app.js", as("vic", "Read"), true, first.etag));
    assert(again.status == 304 && again.content.length == 0 && again.fromCache);
    // SPA: deep links without an extension answer with the entry point
    auto deep = content.byRoute(contentOf("/orders/customers/42", as("vic", "Read")));
    assert(text(deep) == "orders" && deep.cacheControl == "no-cache", deep.cacheControl);
    assert(failsWith(HtmlRepositoryErrorKind.notFound, () { content.byRoute(contentOf("/orders/missing.js", as("vic", "Read"))); }));
    auto stats = content.cacheStats(t, as("vic", "Read"));
    assert(stats.entries >= 2 && stats.hits >= 1, stats.to!string);
    assert(failsWith(HtmlRepositoryErrorKind.forbidden, () { content.purgeCache(t, dev); }));
    assert(content.purgeCache(t, ops).entries >= 2);
    assert(content.cacheStats(t, system).entries == 0);
  }
}

/// Scopes: Read reads, Deploy maintains applications and versions, Manage hosts and routes.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto viewer = as("vic", "Read");
    auto dev = as("dev", "Deploy");
    auto ops = as("ops", "Manage");
    assert(failsWith(HtmlRepositoryErrorKind.forbidden, () { hosts.create(createCommand(t, dev, "h", host("h"))); }));
    hosts.create(createCommand(t, ops, "h", host("h")));
    assert(failsWith(HtmlRepositoryErrorKind.forbidden, () { apps.create(createCommand(t, viewer, "a", app("h", "a"))); }));
    apps.create(createCommand(t, dev, "a", app("h", "a")));
    versions.create(createCommand(t, dev, "v", ver("a", "1.0.0")));
    assert(failsWith(HtmlRepositoryErrorKind.forbidden, () { files.upload(uploadOf(t, viewer, "v", "index.html", "x")); }));
    files.upload(uploadOf(t, dev, "v", "index.html", "x"));
    assert(failsWith(HtmlRepositoryErrorKind.forbidden, () { apps.deploy(deployOf("a", "v", viewer)); }));
    apps.deploy(deployOf("a", "v", ops));
    assert(apps.list(t, viewer).length == 1 && deployments.list(t, viewer).length == 1);
    assert(files.download(t, files.list(t, viewer)[0].id, viewer).content == cast(const(ubyte)[]) "x");
  }
}

/// Multi tenancy: onboarding, plan quotas, suspension and offboarding.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  auto provider = TenantId("default");
  auto admin = as("root", "Admin");
  with (c.ports) {
    TenantInput i;
    i.name = "ACME";
    i.plan = "free";
    i.adminPassword = "acme admin password";
    i.maxApps = 2;
    tenants.create(createCommand(provider, admin, "acme", i));
    assert(failsWith(HtmlRepositoryErrorKind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(tenants.quotaOf(acme).appHosts == 1 && tenants.quotaOf(acme).apps == 2, tenants.quotaOf(acme).to!string);
    hosts.create(createCommand(acme, system, "h", host("h")));
    assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { hosts.create(createCommand(acme, system, "h2", host("h2"))); }),
      "host quota");
    apps.create(createCommand(acme, system, "a", app("h", "a")));
    apps.create(createCommand(acme, system, "b", app("h", "b")));
    assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { apps.create(createCommand(acme, system, "c", app("h", "c"))); }), "quota");
    assert(failsWith(HtmlRepositoryErrorKind.notFound, () { apps.get(t, HtmlAppId("a"), system); }), "tenants are isolated");
    hosts.create(createCommand(t, system, "h", host("h")));
    apps.create(createCommand(t, system, "a", app("h", "a")));
    assert(apps.list(t, system).length == 1, "the same id in another tenant");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).appQuota == 2);

    // content of a tenant is served in its tenant only
    versions.create(createCommand(acme, system, "v", ver("a", "1.0.0")));
    files.upload(uploadOf(acme, system, "v", "index.html", "acme"));
    apps.deploy(deployOf("a", "v", system, acme));
    auto acmeContent = ContentRequest(acme, system, true, "index.html", "");
    assert(text(content.byApp(acmeContent, "a")) == "acme");
    assert(failsWith(HtmlRepositoryErrorKind.notFound, () { content.byApp(contentOf("index.html"), "a"); }));

    TenantInput suspend;
    suspend.status = "suspended";
    tenants.update(updateCommand(provider, admin, "acme", suspend, "status"));
    assert(!tenants.isActive(acme) && statistics.compute(provider).suspendedTenants == 1);
    LoginRequest login;
    login.tenantId = acme;
    login.username = "admin";
    login.password = "acme admin password";
    assert(failsWith(HtmlRepositoryErrorKind.unauthorized, () { authentication.login(login); }) || failsWith(HtmlRepositoryErrorKind.forbidden,
        () { authentication.login(login); }), "suspended tenants cannot log in");
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(apps.list(acme, system).length == 0 && files.list(acme, system).length == 0 && users.listUsers(acme).length == 0,
      "offboarded");
    assert(content.cacheStats(acme, system).entries == 0);
  }
}

/// The built-in login: users, roles, tokens, profile, password, locks and the last administrator.
unittest {
  auto c = newContainer();
  assert(c.ports.users.ensureAdministrator(t, "admin", "admin password 1"));
  assert(!c.ports.users.ensureAdministrator(t, "admin2", "admin password 2"), "only once");
  CreateUserRequest r;
  r.tenantId = t;
  r.actor = UserId("admin");
  r.id = "dana";
  r.password = "developer password";
  r.roles = ["ContentAdministrator"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(HtmlRepositoryErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "dana";
  login.password = "developer password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Deploy", "Manage"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "dana" && ctx.hasScope("Manage"));

  // the own profile and password
  UpdateProfileRequest profile;
  profile.tenantId = t;
  profile.actor = UserId("dana");
  profile.language = "de";
  profile.displayName = "Dana Developer";
  auto me = c.ports.authentication.updateProfile(profile);
  assert(me.language == "de" && me.displayName == "Dana Developer");
  ChangePasswordRequest pw;
  pw.tenantId = t;
  pw.actor = UserId("dana");
  pw.currentPassword = "wrong";
  pw.newPassword = "a new developer password";
  assert(failsWith(HtmlRepositoryErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "developer password";
  pw.newPassword = "developer password";
  assert(failsWith(HtmlRepositoryErrorKind.invalid, () { c.ports.authentication.changePassword(pw); }) || failsWith(
      HtmlRepositoryErrorKind.ruleViolation, () { c.ports.authentication.changePassword(pw); }), "a new password");
  pw.newPassword = "a new developer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new developer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(HtmlRepositoryErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new developer password";
  assert(failsWith(HtmlRepositoryErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dana"), notes.map!(n => n.kind).array.to!string);
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("ContentAdministrator"), Caller.system); }));
  // a custom role
  RoleInput qa;
  qa.name = "Quality";
  qa.scopes = ["Deploy"];
  auto role = c.ports.roles.create(createCommand(t, admin, "Quality", qa));
  assert(role.scopes.canFind("Read") && role.scopes.canFind("Deploy"), role.scopes.to!string);
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}



/// The OData engine with scope enforcement, actions, statistics and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  RequestContext viewer;
  viewer.tenantId = "t";
  viewer.userId = "vic";
  viewer.scopes = ["Read"];
  viewer.authenticated = true;
  RequestContext ops = viewer;
  ops.userId = "ops";
  ops.scopes = ["Read", "Deploy", "Manage"];

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto hostBody = Json(["id": Json("prod"), "name": Json("production"), "labels": Json([Json("prod"), Json("eu")])]);
  assert(status(() { c.engine.create(viewer, "AppHosts", hostBody); }) == 403);
  auto h = c.engine.create(ops, "AppHosts", hostBody);
  assert(h["status"].get!string == "active" && h["apps"].get!long == 0 && h["sizeLimitMb"].get!long == 100, h.toString);
  auto x = c.engine.create(ops, "AppHosts", Json(["name": Json("x"), "status": Json("suspended")]));
  assert(x["status"].get!string == "active", "computed properties are dropped");
  c.engine.remove(ops, "AppHosts", x["id"].get!string);
  assert(status(() { c.engine.create(ops, "AppHosts", Json(["name": Json("y"), "color": Json("red")])); }) == 400,
    "unknown properties");
  auto a = c.engine.create(ops, "Apps", Json(["id": Json("orders"), "appHostId": Json("prod"), "name": Json("orders")]));
  assert(a["appHostName"].get!string == "production" && a["contentPath"].get!string.canFind("/orders/"), a.toString);
  auto v = c.engine.create(ops, "AppVersions", Json(["appId": Json("orders"), "versionCode": Json("1.0.0")]));
  assert(v["nextStatuses"].get!string == "active,archived" && v["editable"].get!bool, v.toString);
  auto f = c.engine.create(ops, "AppFiles", Json(["versionId": v["id"], "path": Json("index.html"),
      "content": Json("<h1>hi</h1>")]));
  assert(f["contentType"].get!string.startsWith("text/html") && f["size"].get!long == 11, f.toString);
  assert(status(() { c.engine.invoke(viewer, "DeployApp", Json(["id": Json("orders"), "versionId": v["id"]])); }) == 403);
  auto d = c.engine.invoke(ops, "DeployApp", Json(["id": Json("orders"), "versionId": v["id"]]));
  assert(d["status"].get!string == "succeeded" && d["versionCode"].get!string == "1.0.0", d.toString);
  assert(status(() { c.engine.create(ops, "Deployments", Json(["appId": Json("orders")])); }) >= 400, "read only");
  c.engine.create(ops, "AppRoutes", Json(["name": Json("orders"), "source": Json("/orders"), "appId": Json("orders")]));
  auto resolved = c.engine.invoke(viewer, "ResolveRoute", Json(["path": Json("/orders/index.html")]));
  assert(resolved["found"].get!bool && resolved["appName"].get!string == "orders", resolved.toString);
  auto listed = c.engine.query(viewer, "AppVersions", ["$filter": "appId eq 'orders'"]);
  assert(listed.total == 1 && listed.rows[0]["status"].get!string == "active");
  c.engine.invoke(ops, "SuspendHost", Json(["id": Json("prod"), "reason": Json("maintenance")]));
  assert(c.engine.read(viewer, "AppHosts", "prod")["status"].get!string == "suspended");
  c.engine.invoke(ops, "ResumeHost", Json(["id": Json("prod")]));
  assert(c.engine.invoke(ops, "UndeployApp", Json(["id": Json("orders")]))["operation"].get!string == "undeploy");
  assert(status(() { c.engine.query(ops, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["appHosts"].get!long == 1 && stats["apps"].get!long == 1 && stats["deployments"].get!long == 2
      && stats["files"].get!long == 1, stats.toString);

  // German messages
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(ops, "AppHosts", hostBody);
    assert(false);
  } catch (EntitySetException e) {
    assert(e.status == 409 && e.msg.canFind("existiert bereits"), e.msg);
  } catch (HtmlRepositoryException e) {
    assert(e.kind == HtmlRepositoryErrorKind.conflict && e.localized("de").length > 0);
  }
}

/// Notifications (suspended and full hosts, failed deployments, changes of others) and the central search.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto ops = as("ops", "Manage");
    hosts.create(createCommand(t, ops, "h", host("production", 1)));
    apps.create(createCommand(t, ops, "orders", app("h", "orders")));
    assert(!notifications.list(t, as("ops", "Read"), "en").any!(n => n.kind == "change"), "not the own changes");
    auto notes = notifications.list(t, as("vic", "Read"), "de");
    assert(notes.any!(n => n.kind == "change" && n.targetType == "app" && n.targetId == "orders"),
      notes.map!(n => n.kind ~ ":" ~ n.targetType).array.to!string);
    versions.create(createCommand(t, ops, "v", ver("orders", "1.0.0")));
    auto big = new char[900 * 1024];
    big[] = 'x';
    files.upload(uploadOf(t, ops, "v", "app.js", big.idup));
    assert(notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "hostFull"));
    try
      apps.deploy(deployOf("orders", "v", ops));
    catch (HtmlRepositoryException) {
    }
    notes = notifications.list(t, as("vic", "Read"), "en");
    assert(notes.any!(n => n.kind == "deploymentFailed" && n.targetId == "orders"), notes.map!(n => n.kind).array.to!string);
    hosts.suspend(t, AppHostId("h"), "", ops);
    assert(notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "hostSuspended"));

    auto hits = search.search(t, "orders", 10, as("vic", "Read"));
    assert(hits.length >= 2 && hits[0].type == "app", hits.map!(x => x.type ~ ":" ~ x.title).array.to!string);
    assert(hits.any!(x => x.type == "version" && x.appId == "orders"));
    assert(search.search(t, "app.js", 10, as("vic", "Read")).any!(x => x.type == "file"));
    assert(!search.search(t, "admin", 10, as("vic", "Read")).any!(x => x.type == "role"));
    assert(search.search(t, "admin", 10, as("root", "Admin")).any!(x => x.type == "role"));
    assert(search.search(TenantId("other"), "orders", 10, as("vic", "Read")).length == 0, "the own tenant only");
  }
}

/// Demo content, the capabilities and the housekeeping of archived versions, deployments and the audit log.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"), clock.now);
  assert(r.hosts == 3 && r.apps == 5 && r.routes == 3 && r.versions >= 6 && r.files > 0, resultJson(r).toString);
  assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo"), clock.now); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.appHosts == 3 && s.suspendedHosts == 1 && s.runtimeHosts == 1 && s.deployedApps == 3 && s.undeployedApps == 1,
    s.to!string);
  assert(s.publicApps == 2 && s.failedDeploymentsLast24h == 1, s.to!string);
  auto caps = capabilitiesJson("memory", "jwt", c.config.policy);
  assert(caps["builtInRoles"].length == 4, caps.toString);
  // archive a deprecated version and let the retention pass
  auto old = c.ports.versions.list(t, system).filter!(v => v.status == VersionStatus.deprecated_).array;
  assert(old.length >= 1);
  c.ports.versions.archive(t, old[0].id, system);
  clock.advance(400 * 86_400);
  auto h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.versions >= 1 && h.files >= 1 && h.deployments >= 1 && h.logEntries > 0, resultJson(h).toString);
  assert(!c.ports.versions.list(t, system).any!(v => v.id == old[0].id));
}

/// File limits: per file and per tenant.
unittest {
  Json[string] o;
  o["storage"] = "memory";
  o["maxFileBytes"] = 10;
  o["maxTenantFileBytes"] = 15;
  auto c = new HtmlRepositoryContainer(loadHtmlRepositoryConfig(o, "/nonexistent"));
  c.audit.log = false;
  auto dev = as("dev", "Deploy");
  with (c.ports) {
    hosts.create(createCommand(t, system, "h", host("h")));
    apps.create(createCommand(t, dev, "a", app("h", "a")));
    versions.create(createCommand(t, dev, "v", ver("a", "1.0.0")));
    assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { files.upload(uploadOf(t, dev, "v", "big.bin", "0123456789X")); }));
    files.upload(uploadOf(t, dev, "v", "a.bin", "0123456789"));
    assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { files.upload(uploadOf(t, dev, "v", "b.bin", "012345")); }),
      "tenant quota");
    files.upload(uploadOf(t, dev, "v", "c.bin", "01234"));
    assert(files.usage(t, dev).percent == 100);
    // an archive that does not fit leaves the version untouched
    UploadArchiveRequest r;
    r.tenantId = t;
    r.caller = dev;
    r.versionId = "v";
    r.content = zipOf(["a.bin": "x", "d.bin": "0123456789", "e.bin": "0123456789"]);
    assert(failsWith(HtmlRepositoryErrorKind.ruleViolation, () { files.uploadArchive(r); }));
    assert(files.usage(t, dev).bytes == 15 && files.list(t, dev, "v").length == 2, "all or nothing");
    // replaced files free their old size
    r.content = zipOf(["a.bin": "01234", "d.bin": "01234"]);
    assert(files.uploadArchive(r).replaced == 1 && files.usage(t, dev).bytes == 15);
  }
}

/// File contents on the file system and through the file document store.
unittest {
  auto dir = buildPath(tempDir, "hr-flow-files-" ~ randomUUID.toString);
  scope (exit)
    () @trusted { if (exists(dir)) rmdirRecurse(dir); }();
  Json[string] o;
  o["storage"] = "file";
  o["dataFile"] = buildPath(dir, "data.json");
  o["fileDirectory"] = buildPath(dir, "files");
  auto c = new HtmlRepositoryContainer(loadHtmlRepositoryConfig(o, "/nonexistent"));
  c.audit.log = false;
  assert(c.fileContents.location == buildPath(dir, "files"));
  c.ports.hosts.create(createCommand(t, system, "h", host("h")));
  c.ports.apps.create(createCommand(t, system, "a", app("h", "a")));
  c.ports.versions.create(createCommand(t, system, "v", ver("a", "1.0.0")));
  auto f = c.ports.files.upload(uploadOf(t, system, "v", "index.html", "persisted"));
  // a second container over the same files sees metadata and content
  auto again = new HtmlRepositoryContainer(loadHtmlRepositoryConfig(o, "/nonexistent"));
  again.audit.log = false;
  assert(again.ports.files.download(t, f.id, as("vic", "Read")).content == cast(const(ubyte)[]) "persisted");
}
