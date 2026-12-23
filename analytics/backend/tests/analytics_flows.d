/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: data connections and
/// insight assets (references, unique names, quotas, deletes in use, the
/// asset lifecycle, visibility of drafts and private assets, connection
/// checks), tenants (onboarding, plan quotas, suspension, offboarding), the
/// scopes (Read / Publish / Manage / Admin), the built-in login (users,
/// roles, profile, password, locks), the OData engine with scope
/// enforcement, notifications, the central search, demo content,
/// housekeeping and every storage backend (MongoDB only with
/// ANALYTICS_TEST_MONGO_URI).
module backend.tests.analytics_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.range : iota;
import std.string : replace, startsWith, toLower;
import std.uuid : randomUUID;
import uim.platform.analytics;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private AnalyticsContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new AnalyticsContainer(loadAnalyticsConfig(o, "/nonexistent"), storage,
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

private ConnectionInput connection(string name, string type = "hana", string url = "https://hana.example.com") {
  ConnectionInput i;
  i.name = name;
  i.connectionType = type;
  i.mode = type == "file" ? "import" : "live";
  i.authentication = "sso";
  i.sourceSystem = name.toLower.replace(" ", "-");
  i.url = url;
  return i;
}

private AssetInput asset(string name, string connectionId = "hana", string kind = "story", string[] measures = ["revenue"],
  string folder = "/Finance") {
  AssetInput i;
  i.name = name;
  i.kind = kind;
  i.connectionId = connectionId;
  i.folder = folder;
  i.dimensions = ["region", "segment"];
  i.measures = measures;
  return i;
}

/// Connections and assets with their lifecycle, on any storage.
private void contentFlow(AnalyticsContainer c) {
  with (c.ports) {
    auto mia = as("mia", "Manage");
    connections.create(createCommand(t, mia, "hana", connection("HANA Prod")));
    connections.create(createCommand(t, mia, "files", connection("Uploads", "file", "")));
    auto story = assets.create(createCommand(t, mia, "revenue", asset("Revenue Pulse")));
    assert(story.sourceSystem == "hana-prod" && story.status == AssetStatus.draft, "copied from the connection");
    assets.create(createCommand(t, mia, "leads", asset("Leads", "files", "dataset", [], "/Marketing")));
    auto published = assets.transition(t, AssetId("revenue"), AssetAction.publish, mia);
    assert(published.status == AssetStatus.published && published.version_ == 1 && published.publishedBy == UserId("mia"));
    assets.transition(t, AssetId("revenue"), AssetAction.unpublish, mia);
    assert(assets.transition(t, AssetId("revenue"), AssetAction.publish, mia).version_ == 2, "every publication counts");
    assets.transition(t, AssetId("leads"), AssetAction.publish, mia); // datasets need no measure
    auto copy = assets.copy(t, AssetId("revenue"), "", mia);
    assert(copy.name == "Revenue Pulse (copy)" && copy.status == AssetStatus.draft && copy.version_ == 0);
    assets.transition(t, copy.id, AssetAction.archive, mia);
    assert(failsWith(AnalyticsErrorKind.ruleViolation, () {
        assets.update(updateCommand(t, mia, copy.id.value, asset("Renamed"), "name"));
      }), "archived assets are read-only");
    assets.transition(t, copy.id, AssetAction.restore, mia);
    assets.remove(t, copy.id, mia);
    auto check = connections.check(t, ConnectionId("hana"), mia);
    assert(check.ok && check.status == "active");
    assert(assets.countByKind(t, system)[AssetKind.story] == 1);
  }
}

///
unittest {
  auto c = newContainer();
  contentFlow(c);
  foreach (type; ["connection.created", "asset.published", "asset.unpublished", "asset.archived", "asset.restored",
      "asset.deleted"])
    assert(c.audit.types.canFind(type), type);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-analytics-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  contentFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  contentFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) sees the same data
  auto other = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  assert(other.ports.connections.list(t, system).length == 2 && other.ports.assets.list(t, system).length == 2);
  auto revenue = other.ports.assets.get(t, AssetId("revenue"), system);
  assert(revenue.version_ == 2 && revenue.measures == ["revenue"] && revenue.dimensions == ["region", "segment"]);

  auto mongoUri = () @trusted { return environment.get("ANALYTICS_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_analytics_test_" ~ randomUUID.toString[0 .. 8];
    contentFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// References, unique names, immutable attributes, deletes in use and the scopes.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto mia = as("mia", "Manage");
    auto vic = as("vic", "Read");
    auto pat = as("pat", "Publish");
    assert(failsWith(AnalyticsErrorKind.forbidden, () { connections.create(createCommand(t, vic, "x", connection("X"))); }));
    connections.create(createCommand(t, mia, "hana", connection("HANA")));
    assert(failsWith(AnalyticsErrorKind.conflict, () { connections.create(createCommand(t, mia, "h2", connection("hana"))); }),
      "names are unique (case insensitive)");
    assert(failsWith(AnalyticsErrorKind.invalid, () {
        connections.create(createCommand(t, mia, "h3", connection("No address", "hana", "")));
      }), "remote connections need an address");
    assert(failsWith(AnalyticsErrorKind.invalid, () {
        connections.update(updateCommand(t, mia, "hana", connection("HANA", "sql"), "connectionType"));
      }), "the type is fixed");
    assert(failsWith(AnalyticsErrorKind.notFound, () { assets.create(createCommand(t, mia, "a", asset("A", "nope"))); }));
    assets.create(createCommand(t, mia, "a", asset("A")));
    assets.create(createCommand(t, mia, "b", asset("A", "hana", "story", ["revenue"], "/Sales")));
    assert(failsWith(AnalyticsErrorKind.conflict, () { assets.create(createCommand(t, mia, "c", asset("a"))); }),
      "names are unique per folder");
    assert(failsWith(AnalyticsErrorKind.ruleViolation, () { connections.remove(t, ConnectionId("hana"), mia); }),
      "in use by assets");
    assert(failsWith(AnalyticsErrorKind.forbidden, () { assets.transition(t, AssetId("a"), AssetAction.publish, vic); }));
    assert(failsWith(AnalyticsErrorKind.notFound, () { assets.get(t, AssetId("a"), pat); }), "drafts belong to their creator");
    assets.transition(t, AssetId("a"), AssetAction.publish, mia);
    assert(assets.get(t, AssetId("a"), pat).isPublished && assets.list(t, vic).length == 1);
    assets.transition(t, AssetId("a"), AssetAction.unpublish, pat);
    assets.transition(t, AssetId("a"), AssetAction.publish, mia);
    assert(failsWith(AnalyticsErrorKind.forbidden, () { assets.transition(t, AssetId("a"), AssetAction.archive, pat); }));
    assert(failsWith(AnalyticsErrorKind.ruleViolation, () { assets.remove(t, AssetId("a"), mia); }), "published assets stay");
    assets.remove(t, AssetId("a"), as("root", "Admin", "Manage"));
    // private assets
    auto priv = asset("Private");
    priv.visibility = "private";
    assets.create(createCommand(t, mia, "p", priv));
    assets.transition(t, AssetId("p"), AssetAction.publish, mia);
    assert(failsWith(AnalyticsErrorKind.notFound, () { assets.get(t, AssetId("p"), vic); }));
    assert(assets.get(t, AssetId("p"), as("root", "Admin")).name == "Private");
  }
}

/// What may be published: measures, the state of the connection, archived assets; connection checks.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto mia = as("mia", "Manage");
    connections.create(createCommand(t, mia, "hana", connection("HANA")));
    auto sql = connection("Warehouse", "sql", "https://dwh.example.com");
    sql.authentication = "basic";
    sql.technicalUser = "REPORTING";
    connections.create(createCommand(t, mia, "dwh", sql));
    assets.create(createCommand(t, mia, "empty", asset("No measures", "hana", "story", [])));
    assert(failsWith(AnalyticsErrorKind.ruleViolation, () { assets.transition(t, AssetId("empty"), AssetAction.publish, mia); }));
    assets.create(createCommand(t, mia, "dwh-story", asset("DWH story", "dwh")));
    auto check = connections.check(t, ConnectionId("dwh"), mia, "de");
    assert(!check.ok && check.status == "error" && check.message.canFind("JDBC"), check.message);
    assert(failsWith(AnalyticsErrorKind.ruleViolation, () {
        assets.transition(t, AssetId("dwh-story"), AssetAction.publish, mia);
      }), "the connection fails");
    sql.url = "jdbc:postgresql://dwh.example.com/reporting";
    connections.update(updateCommand(t, mia, "dwh", sql, "url"));
    assert(connections.check(t, ConnectionId("dwh"), mia).ok);
    assets.transition(t, AssetId("dwh-story"), AssetAction.publish, mia);
    assert(failsWith(AnalyticsErrorKind.ruleViolation, () {
        assets.update(updateCommand(t, mia, "dwh-story", asset("DWH story", "dwh", "story", []), "measures"));
      }), "a published asset stays publishable");
    assets.transition(t, AssetId("dwh-story"), AssetAction.archive, mia);
    assert(failsWith(AnalyticsErrorKind.ruleViolation, () {
        assets.transition(t, AssetId("dwh-story"), AssetAction.publish, mia);
      }), "restore first");
    auto tooMany = asset("Labels");
    tooMany.tags = iota(0, 101).map!(i => "t" ~ i.to!string).array;
    assert(failsWith(AnalyticsErrorKind.invalid, () { assets.create(createCommand(t, mia, "labels", tooMany)); }));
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
    i.maxAssets = 2;
    tenants.create(createCommand(provider, admin, "acme", i));
    assert(failsWith(AnalyticsErrorKind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(tenants.quotaOf(acme).assets == 2 && tenants.quotaOf(acme).connections == 2);
    connections.create(createCommand(acme, system, "a", connection("A")));
    connections.create(createCommand(acme, system, "b", connection("B")));
    assert(failsWith(AnalyticsErrorKind.ruleViolation, () {
        connections.create(createCommand(acme, system, "c", connection("C")));
      }), "connection quota");
    assets.create(createCommand(acme, system, "x", asset("X", "a")));
    assets.create(createCommand(acme, system, "y", asset("Y", "a")));
    assert(failsWith(AnalyticsErrorKind.ruleViolation, () { assets.create(createCommand(acme, system, "z", asset("Z", "a"))); }),
      "asset quota");
    assert(failsWith(AnalyticsErrorKind.notFound, () { assets.get(t, AssetId("x"), system); }), "tenants are isolated");
    assert(failsWith(AnalyticsErrorKind.notFound, () { assets.create(createCommand(t, system, "x", asset("X", "a"))); }),
      "no connection of another tenant");
    connections.create(createCommand(t, system, "a", connection("A")));
    assert(connections.list(t, system).length == 1, "the same id in another tenant");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).assetQuota == 2);
    TenantInput suspend;
    suspend.status = "suspended";
    tenants.update(updateCommand(provider, admin, "acme", suspend, "status"));
    assert(!tenants.isActive(acme) && statistics.compute(provider).suspendedTenants == 1);
    LoginRequest login;
    login.tenantId = acme;
    login.username = "admin";
    login.password = "acme admin password";
    assert(failsWith(AnalyticsErrorKind.unauthorized, () { authentication.login(login); }) || failsWith(AnalyticsErrorKind.forbidden,
        () { authentication.login(login); }), "suspended tenants cannot log in");
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(assets.list(acme, system).length == 0 && users.listUsers(acme).length == 0, "offboarded");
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
  r.roles = ["Modeler"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(AnalyticsErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "dana";
  login.password = "developer password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Publish", "Manage"], ok.scopes.to!string);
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
  assert(failsWith(AnalyticsErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "developer password";
  pw.newPassword = "developer password";
  assert(failsWith(AnalyticsErrorKind.invalid, () { c.ports.authentication.changePassword(pw); }) || failsWith(
      AnalyticsErrorKind.ruleViolation, () { c.ports.authentication.changePassword(pw); }), "a new password");
  pw.newPassword = "a new developer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new developer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(AnalyticsErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new developer password";
  assert(failsWith(AnalyticsErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dana"), notes.map!(n => n.kind).array.to!string);
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(AnalyticsErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(AnalyticsErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(AnalyticsErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Modeler"), Caller.system); }));
  // a custom role
  RoleInput qa;
  qa.name = "Quality";
  qa.scopes = ["Publish"];
  auto role = c.ports.roles.create(createCommand(t, admin, "Quality", qa));
  assert(role.scopes.canFind("Read") && role.scopes.canFind("Publish"), role.scopes.to!string);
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
  RequestContext dev = viewer;
  dev.userId = "mia";
  dev.scopes = ["Read", "Publish", "Manage"];

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto body_ = Json(["id": Json("hana"), "name": Json("HANA"), "connectionType": Json("hana"),
      "sourceSystem": Json("hana-prod"), "url": Json("https://hana.example.com")]);
  assert(status(() { c.engine.create(viewer, "Connections", body_); }) == 403);
  auto row = c.engine.create(dev, "Connections", body_);
  assert(row["status"].get!string == "active" && row["assets"].get!long == 0, row.toString);
  auto a = c.engine.create(dev, "Assets", Json(["id": Json("rev"), "name": Json("Revenue"), "connectionId": Json("hana"),
      "measures": Json([Json("revenue")]), "status": Json("published"), "version": Json(7)]));
  assert(a["status"].get!string == "draft" && a["version"].get!long == 0 && a["connectionName"].get!string == "HANA",
    "computed properties are dropped");
  assert(status(() { c.engine.create(dev, "Assets", Json(["name": Json("x"), "color": Json("red")])); }) == 400,
    "unknown properties");
  assert(status(() { c.engine.invoke(viewer, "PublishAsset", Json(["id": Json("rev")])); }) == 403);
  auto published = c.engine.invoke(dev, "PublishAsset", Json(["id": Json("rev")]));
  assert(published["status"].get!string == "published" && published["publishedAt"].type == Json.Type.string);
  auto listed = c.engine.query(viewer, "Assets", ["$filter": "status eq 'published' and connectionId eq 'hana'"]);
  assert(listed.total == 1 && listed.rows[0]["measuresText"].get!string == "revenue");
  assert(c.engine.read(viewer, "Connections", "hana")["assets"].get!long == 1);
  auto checked = c.engine.invoke(dev, "CheckConnection", Json(["id": Json("hana")]));
  assert(checked["ok"].get!bool, checked.toString);
  auto copy = c.engine.invoke(dev, "CopyAsset", Json(["id": Json("rev"), "name": Json("Revenue 2")]));
  assert(copy["status"].get!string == "draft" && copy["name"].get!string == "Revenue 2");
  assert(status(() { c.engine.query(dev, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["assets"].get!long == 2 && stats["publishedAssets"].get!long == 1
      && stats["publicationsLast24h"].get!long == 1, stats.toString);

  // German messages
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.invoke(dev, "UnpublishAsset", Json(["id": copy["id"]]));
    assert(false);
  } catch (EntitySetException e) {
    assert(e.status == 422 && e.msg.canFind("nicht veröffentlicht"), e.msg);
  }
}

/// Notifications (changes of others, failing connections, stale drafts) and the central search.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  with (c.ports) {
    auto mia = as("mia", "Manage");
    connections.create(createCommand(t, mia, "hana", connection("HANA")));
    auto gone = connection("Gone");
    connections.create(createCommand(t, mia, "gone", gone));
    connections.remove(t, ConnectionId("gone"), mia);
    auto story = asset("Revenue Pulse");
    story.tags = ["board"];
    assets.create(createCommand(t, mia, "rev", story));
    assets.transition(t, AssetId("rev"), AssetAction.publish, mia);
    assert(!notifications.list(t, as("mia", "Read"), "en").any!(n => n.kind == "change"), "not the own changes");
    auto notes = notifications.list(t, as("vic", "Read"), "en");
    assert(notes.any!(n => n.kind == "change" && n.targetType == "asset" && n.targetId == "rev"
        && n.title.canFind("Revenue Pulse")), notes.map!(n => n.title).array.to!string);
    assert(notes.any!(n => n.title.canFind("Gone") && n.targetId.length == 0), "the name of what was deleted");

    // the connection starts failing: its published asset is reported too
    ConnectionInput off;
    off.status = "inactive";
    connections.update(updateCommand(t, mia, "hana", off, "status"));
    notes = notifications.list(t, as("vic", "Read"), "de");
    assert(notes.any!(n => n.kind == "unusableAsset" && n.targetId == "rev" && n.title.canFind("veröffentlichte")),
      notes.map!(n => n.title).array.to!string);
    off.status = "active";
    off.url = "";
    assert(failsWith(AnalyticsErrorKind.invalid, () {
        connections.update(updateCommand(t, mia, "hana", off, "status", "url"));
      }));
    assets.create(createCommand(t, mia, "draft", asset("Old draft")));
    clock.advance(31 * 86_400);
    assert(notifications.list(t, mia, "en").any!(n => n.kind == "staleDrafts"));
    assert(!notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "staleDrafts"), "only the own drafts");

    auto vic = as("vic", "Read");
    assert(search.search(t, "revenue", 10, vic)[0].type == "asset");
    assert(search.search(t, "board", 10, vic).any!(x => x.id == "rev"), "tags are searched");
    assert(search.search(t, "hana", 10, vic).any!(x => x.type == "connection"));
    assert(!search.search(t, "old draft", 10, vic).any!(x => x.id == "draft"), "drafts of others are not found");
    assert(search.search(t, "old draft", 10, mia).any!(x => x.id == "draft"));
    assert(!search.search(t, "admin", 10, vic).any!(x => x.type == "role"));
    assert(search.search(t, "admin", 10, as("root", "Admin")).any!(x => x.type == "role"));
  }
}

/// Demo content, the capabilities and the housekeeping.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"));
  assert(r.connections == 5 && r.assets == 6 && r.published == 3, resultJson(r).toString);
  assert(failsWith(AnalyticsErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo")); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.connections == 5 && s.failedConnections == 1 && s.activeConnections == 4, s.to!string);
  assert(s.publishedAssets == 3 && s.draftAssets == 2 && s.archivedAssets == 1 && s.stories == 1, s.to!string);
  assert(c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "connectionError" && n.targetId == "warehouse"));
  auto caps = capabilitiesJson("memory", "jwt", c.config.policy);
  assert(caps["builtInRoles"].length == 4 && caps["enumerations"]["ConnectionType"].length == 7, caps.toString);
  clock.advance(40 * 86_400);
  auto h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.checkedConnections == 5 && h.failedConnections == 1 && h.logEntries > 0, resultJson(h).toString);
  assert(c.ports.housekeeping.run(t, UserId("system")).checkedConnections == 0, "checked again only when due");
}
