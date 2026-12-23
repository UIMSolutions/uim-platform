/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: applications and their
/// content (validation, routes, start page, references, cascades), project
/// roles, credentials, the check, builds and releases, tenants (onboarding,
/// plan quotas, suspension, offboarding), the scopes (Read / Build / Design /
/// Admin), the built-in login (users, roles, profile, password, locks), the
/// OData engine with scope enforcement, notifications, the central search,
/// demo content, housekeeping and every storage backend (MongoDB only with
/// BUILD_APPS_TEST_MONGO_URI).
module backend.tests.build_apps_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.build_apps;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private BuildAppsContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new BuildAppsContainer(loadBuildAppsConfig(o, "/nonexistent"), storage,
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

private ApplicationInput app(string name, string type = "web") {
  ApplicationInput i;
  i.name = name;
  i.appType = type;
  return i;
}

private PageInput page(string applicationId, string name, string tree = `[{"component":"card"}]`) {
  PageInput i;
  i.applicationId = applicationId;
  i.name = name;
  i.componentTree = tree;
  return i;
}

private ComponentInput component(string name) {
  ComponentInput i;
  i.name = name;
  i.category = "display";
  return i;
}

private StartBuildRequest buildOf(string applicationId, Caller caller, string target = "") {
  StartBuildRequest r;
  r.tenantId = t;
  r.caller = caller;
  r.applicationId = applicationId;
  r.buildTarget = target;
  return r;
}

/// Design, build, release and delete an application, on any storage.
private void designFlow(BuildAppsContainer c) {
  with (c.ports) {
    components.create(createCommand(t, system, "card", component("Card")));
    applications.create(createCommand(t, system, "shop", app("Shop")));
    auto empty = builds.start(buildOf("shop", system));
    assert(!empty.succeeded && empty.findings.length == 1 && empty.findings[0].code == "noPages" && empty.artifact.length == 0);
    assert(applications.get(t, ApplicationId("shop"), system).buildState == BuildState.failed);

    auto home = pages.create(createCommand(t, system, "home", page("shop", "Home")));
    assert(home.isStartPage && home.route == "/" && home.sortOrder == 1, "the first page starts the application");
    auto orders = pages.create(createCommand(t, system, "orders", page("shop", "My Orders")));
    assert(!orders.isStartPage && orders.route == "/my-orders" && orders.sortOrder == 2);
    assert(applications.get(t, ApplicationId("shop"), system).buildState == BuildState.notBuilt, "changed since");

    auto ok = builds.start(buildOf("shop", system));
    assert(ok.succeeded && ok.buildTarget == BuildTarget.web && ok.version_ == "1.0.0", ok.buildLog.to!string);
    auto bundle = parseJsonString(ok.artifact);
    assert(bundle["pages"].length == 2 && bundle["components"].length == 1 && bundle["format"].get!string == bundleFormat);
    auto a = applications.get(t, ApplicationId("shop"), system);
    assert(a.buildState == BuildState.succeeded && a.lastBuildId == ok.id && a.builds == 2);

    // release: failed builds cannot be deployed, a new release replaces the old one
    assert(failsWith(BuildAppsErrorKind.ruleViolation, () { builds.deploy(t, empty.id, "", system); }));
    builds.deploy(t, ok.id, "https://shop.example.com", system);
    assert(applications.get(t, ApplicationId("shop"), system).status == AppStatus.published);
    auto next = builds.start(buildOf("shop", system));
    builds.deploy(t, next.id, "", system);
    assert(!builds.get(t, ok.id, system).isDeployed && builds.get(t, next.id, system).isDeployed);
    assert(failsWith(BuildAppsErrorKind.ruleViolation, () { builds.remove(t, next.id, system); }), "deployed");
    builds.withdraw(t, next.id, system);
    assert(applications.get(t, ApplicationId("shop"), system).status == AppStatus.active);
    builds.remove(t, next.id, system);

    // stored completely
    auto again = builds.get(t, empty.id, system);
    assert(again.findings == empty.findings && again.buildLog == empty.buildLog);
    assert(builds.list(t, system)[0].id == ok.id, "newest first");
    applications.create(createCommand(t, system, "other", app("Other")));
    // deleting an application removes its content, and nothing else
    applications.remove(t, ApplicationId("shop"), system);
    assert(pages.list(t, system).length == 0 && builds.list(t, system).length == 0 && members.list(t, system).length == 1);
  }
}

unittest {
  auto c = newContainer();
  designFlow(c);
  foreach (e; ["application.created", "page.created", "build.failed", "build.succeeded", "build.deployed", "build.withdrawn"])
    assert(c.audit.types.canFind(e), e ~ " in " ~ c.audit.types.to!string);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-build-apps-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  designFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  designFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) sees the same data
  auto other = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  assert(other.ports.applications.list(t, system).length == 1 && other.ports.components.list(t, system).length == 1);

  auto mongoUri = () @trusted { return environment.get("BUILD_APPS_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_build_apps_test_" ~ randomUUID.toString[0 .. 8];
    designFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Rules of the content: names, routes, the start page, references, archived applications.
unittest {
  auto c = newContainer();
  with (c.ports) {
    applications.create(createCommand(t, system, "a", app("Shop")));
    applications.create(createCommand(t, system, "b", app("Portal")));
    assert(failsWith(BuildAppsErrorKind.conflict, () { applications.create(createCommand(t, system, "c", app("SHOP"))); }));
    assert(failsWith(BuildAppsErrorKind.invalid, () { applications.create(createCommand(t, system, "c", app("X", "desktop"))); }));
    pages.create(createCommand(t, system, "p1", page("a", "Home")));
    pages.create(createCommand(t, system, "p2", page("a", "List")));
    pages.create(createCommand(t, system, "p3", page("b", "Home")));
    assert(failsWith(BuildAppsErrorKind.conflict, () { pages.create(createCommand(t, system, "p4", page("a", "home"))); }));
    assert(failsWith(BuildAppsErrorKind.notFound, () { pages.create(createCommand(t, system, "p4", page("nope", "X"))); }));
    assert(failsWith(BuildAppsErrorKind.invalid, () { pages.create(createCommand(t, system, "p4", page("a", "X", "{oops"))); }));
    PageInput change;
    change.route = "/";
    assert(failsWith(BuildAppsErrorKind.conflict, () { pages.update(updateCommand(t, system, "p2", change, "route")); }));
    change.applicationId = "b";
    assert(failsWith(BuildAppsErrorKind.invalid, () { pages.update(updateCommand(t, system, "p2", change, "applicationId")); }),
      "content does not move");
    // one start page
    change.isStartPage = true;
    pages.update(updateCommand(t, system, "p2", change, "isStartPage"));
    assert(!pages.get(t, PageId("p1"), system).isStartPage && pages.get(t, PageId("p3"), system).isStartPage);
    // a changed attribute can be cleared, the others stay
    change = PageInput.init;
    pages.update(updateCommand(t, system, "p1", change, "componentTree"));
    assert(pages.get(t, PageId("p1"), system).componentTree == "" && pages.get(t, PageId("p1"), system).name == "Home");

    // flows belong to a page of the same application and go with it
    FlowInput f;
    f.applicationId = "a";
    f.name = "Load";
    f.trigger = "pageMount";
    assert(failsWith(BuildAppsErrorKind.invalid, () { flows.create(createCommand(t, system, "f1", f)); }));
    f.pageId = "p3";
    assert(failsWith(BuildAppsErrorKind.notFound, () { flows.create(createCommand(t, system, "f1", f)); }), "other application");
    f.pageId = "p2";
    flows.create(createCommand(t, system, "f1", f));
    pages.remove(t, PageId("p2"), system);
    assert(flows.list(t, system).length == 0 && pages.get(t, PageId("p1"), system).isStartPage, "the next page starts");

    // components in use stay
    components.create(createCommand(t, system, "card", component("Card")));
    assert(failsWith(BuildAppsErrorKind.ruleViolation, () { components.remove(t, UIComponentId("card"), system); }));

    // archived applications are read only until they are active again
    ApplicationInput status;
    status.status = "archived";
    applications.update(updateCommand(t, system, "b", status, "status"));
    assert(failsWith(BuildAppsErrorKind.ruleViolation, () { pages.create(createCommand(t, system, "p5", page("b", "New"))); }));
    assert(failsWith(BuildAppsErrorKind.ruleViolation, () { builds.start(buildOf("b", system)); }));
    status.name = "Renamed";
    assert(failsWith(BuildAppsErrorKind.ruleViolation, () { applications.update(updateCommand(t, system, "b", status, "name")); }));
    status.status = "published";
    assert(failsWith(BuildAppsErrorKind.ruleViolation, () { applications.update(updateCommand(t, system, "b", status, "status")); }),
      "published by a release only");
    status.status = "active";
    applications.update(updateCommand(t, system, "b", status, "status"));
    pages.create(createCommand(t, system, "p5", page("b", "New")));
    // targets follow the type
    assert(failsWith(BuildAppsErrorKind.ruleViolation, () { builds.start(buildOf("b", system, "ios")); }));
  }
}

/// Credentials: sealed at rest, kept by updates without them, never delivered or logged.
unittest {
  auto c = newContainer();
  with (c.ports) {
    applications.create(createCommand(t, system, "a", app("Shop")));
    pages.create(createCommand(t, system, "p", page("a", "Home", "")));
    ConnectionInput i;
    i.applicationId = "a";
    i.name = "ERP";
    i.baseUrl = "https://erp.example.com";
    i.authMethod = "basicAuth";
    assert(!connections.create(createCommand(t, system, "erp", i)).isComplete);
    assert(checkCodes(builds.check(t, ApplicationId("a"), system)).canFind("connectionIncomplete"));
    i.credentials = "ada:topsecret";
    connections.update(updateCommand(t, system, "erp", i, "credentials"));
    auto stored = c.store.get("ba.connections", "t", "erp");
    assert(!stored.toString.canFind("topsecret") && isSealed(stored["credentials"].get!string));
    assert(c.cipher.open(stored["credentials"].get!string) == "ada:topsecret");
    i.description = "changed";
    i.credentials = "";
    auto e = connections.update(updateCommand(t, system, "erp", i, "description", "credentials"));
    assert(e.hasCredentials && e.description == "changed", "an empty value keeps the stored one");
    auto b = builds.start(buildOf("a", system));
    assert(b.succeeded && !b.artifact.canFind("topsecret") && !b.artifact.canFind("enc:v1"));
    auto row = c.engine.read(RequestContext.local("t", "test", "ada"), "Connections", "erp");
    assert(row["credentials"].type == Json.Type.null_ && row["hasCredentials"].get!bool && !row.toString.canFind("enc:v1"));
    assert(!c.audit.entries.to!string.canFind("topsecret"));
    i.authMethod = "none";
    assert(!connections.update(updateCommand(t, system, "erp", i, "authMethod")).hasCredentials, "no longer needed: removed");
  }
}

private string[] checkCodes(Finding[] findings) {
  return findings.map!(f => f.code).array;
}

/// Scopes and project roles.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto dana = as("dana", "Design");
    auto erik = as("erik", "Design");
    auto tom = as("tom", "Build");
    auto vic = as("vic", "Read");
    applications.create(createCommand(t, dana, "a", app("Shop")));
    auto mine = members.list(t, system);
    assert(mine.length == 1 && mine[0].userId.value == "dana" && mine[0].isOwner, "the creator owns the project");
    assert(failsWith(BuildAppsErrorKind.forbidden, () { applications.create(createCommand(t, vic, "b", app("B"))); }));
    // Design alone is not enough: the project role decides
    assert(failsWith(BuildAppsErrorKind.forbidden, () { pages.create(createCommand(t, erik, "p", page("a", "Home"))); }));
    assert(failsWith(BuildAppsErrorKind.forbidden, () { builds.start(buildOf("a", tom)); }));
    MemberInput m;
    m.applicationId = "a";
    m.userId = "erik";
    m.role = "editor";
    m.status = "invited";
    assert(failsWith(BuildAppsErrorKind.forbidden, () { members.create(createCommand(t, erik, "", m)); }), "owners invite");
    auto invited = members.create(createCommand(t, dana, "m-erik", m));
    assert(invited.invitedAt > 0 && invited.joinedAt == 0);
    assert(failsWith(BuildAppsErrorKind.forbidden, () { pages.create(createCommand(t, erik, "p", page("a", "Home"))); }), "not yet");
    m.status = "active";
    assert(members.update(updateCommand(t, dana, "m-erik", m, "status")).joinedAt > 0);
    pages.create(createCommand(t, erik, "p", page("a", "Home", "")));
    assert(failsWith(BuildAppsErrorKind.conflict, () { members.create(createCommand(t, dana, "", m)); }), "one entry per user");
    assert(failsWith(BuildAppsErrorKind.forbidden, () { applications.remove(t, ApplicationId("a"), erik); }), "owners delete");
    m.userId = "tom";
    m.role = "tester";
    members.create(createCommand(t, dana, "m-tom", m));
    auto b = builds.start(buildOf("a", tom));
    assert(b.succeeded);
    assert(failsWith(BuildAppsErrorKind.forbidden, () { builds.deploy(t, b.id, "", tom); }), "testers build, editors release");
    builds.deploy(t, b.id, "", erik);
    // the last owner stays
    m.role = "viewer";
    assert(failsWith(BuildAppsErrorKind.ruleViolation, () { members.update(updateCommand(t, dana, mine[0].id.value, m, "role")); }));
    assert(failsWith(BuildAppsErrorKind.ruleViolation, () { members.remove(t, mine[0].id, dana); }));
    m.role = "owner";
    members.update(updateCommand(t, dana, "m-erik", m, "role"));
    members.remove(t, mine[0].id, dana);
    assert(failsWith(BuildAppsErrorKind.forbidden, () { applications.remove(t, ApplicationId("a"), dana); }));
    // administrators may do everything
    applications.remove(t, ApplicationId("a"), as("root", "Admin", "Design"));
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
    i.maxApplications = 2;
    tenants.create(createCommand(provider, admin, "acme", i));
    assert(failsWith(BuildAppsErrorKind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(tenants.quotaOf(acme).applications == 2 && tenants.quotaOf(acme).buildsPerDay == 20);
    applications.create(createCommand(acme, system, "a", app("App A")));
    applications.create(createCommand(acme, system, "b", app("App B")));
    assert(failsWith(BuildAppsErrorKind.ruleViolation, () {
        applications.create(createCommand(acme, system, "c", app("App C")));
      }), "quota");
    assert(failsWith(BuildAppsErrorKind.notFound, () { applications.get(t, ApplicationId("a"), system); }), "tenants are isolated");
    applications.create(createCommand(t, system, "a", app("App A")));
    assert(applications.list(t, system).length == 1, "the same id in another tenant");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).applicationQuota == 2);
    TenantInput suspend;
    suspend.status = "suspended";
    tenants.update(updateCommand(provider, admin, "acme", suspend, "status"));
    assert(!tenants.isActive(acme) && statistics.compute(provider).suspendedTenants == 1);
    LoginRequest login;
    login.tenantId = acme;
    login.username = "admin";
    login.password = "acme admin password";
    assert(failsWith(BuildAppsErrorKind.unauthorized, () { authentication.login(login); }) || failsWith(BuildAppsErrorKind.forbidden,
        () { authentication.login(login); }), "suspended tenants cannot log in");
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(applications.list(acme, system).length == 0 && users.listUsers(acme).length == 0, "offboarded");
  }
}

/// The daily build quota of a plan.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  with (c.ports) {
    TenantInput i;
    i.name = "Tiny";
    i.plan = "free";
    i.adminPassword = "tiny admin password";
    i.maxBuildsPerDay = 2;
    tenants.create(createCommand(TenantId("default"), as("root", "Admin"), "tiny", i));
    auto tiny = TenantId("tiny");
    applications.create(createCommand(tiny, system, "a", app("A")));
    auto r = buildOf("a", system);
    r.tenantId = tiny;
    builds.start(r);
    builds.start(r);
    assert(failsWith(BuildAppsErrorKind.ruleViolation, () { builds.start(r); }), "builds per day");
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
  r.roles = ["Developer"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(BuildAppsErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "dana";
  login.password = "developer password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Build", "Design"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "dana" && ctx.hasScope("Design"));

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
  assert(failsWith(BuildAppsErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "developer password";
  pw.newPassword = "developer password";
  assert(failsWith(BuildAppsErrorKind.invalid, () { c.ports.authentication.changePassword(pw); }) || failsWith(
      BuildAppsErrorKind.ruleViolation, () { c.ports.authentication.changePassword(pw); }), "a new password");
  pw.newPassword = "a new developer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new developer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(BuildAppsErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new developer password";
  assert(failsWith(BuildAppsErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dana"), notes.map!(n => n.kind).array.to!string);
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(BuildAppsErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(BuildAppsErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(BuildAppsErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Developer"), Caller.system); }));
  // a custom role
  RoleInput qa;
  qa.name = "Quality";
  qa.scopes = ["Build"];
  auto role = c.ports.roles.create(createCommand(t, admin, "Quality", qa));
  assert(role.scopes.canFind("Read") && role.scopes.canFind("Build"), role.scopes.to!string);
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
  dev.userId = "dana";
  dev.scopes = ["Read", "Build", "Design"];

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto body_ = Json(["id": Json("shop"), "name": Json("Shop"), "appType": Json("web")]);
  assert(status(() { c.engine.create(viewer, "Applications", body_); }) == 403);
  auto row = c.engine.create(dev, "Applications", body_);
  assert(row["buildState"].get!string == "notBuilt" && row["myRole"].get!string == "owner" && row["canManage"].get!bool, row.toString);
  assert(!c.engine.read(viewer, "Applications", "shop")["canEdit"].get!bool);
  auto x = c.engine.create(dev, "Applications", Json(["name": Json("X"), "buildState": Json("succeeded")]));
  assert(x["buildState"].get!string == "notBuilt", "computed properties are dropped");
  c.engine.remove(dev, "Applications", x["id"].get!string);
  assert(status(() { c.engine.create(dev, "Applications", Json(["name": Json("Y"), "color": Json("red")])); }) == 400,
    "unknown properties");
  auto check = c.engine.invoke(viewer, "CheckApplication", Json(["id": Json("shop")]));
  assert(!check["valid"].get!bool && check["errors"].get!long == 1, check.toString);
  assert(status(() { c.engine.invoke(viewer, "StartBuild", Json(["applicationId": Json("shop")])); }) == 403);
  auto failed = c.engine.invoke(dev, "StartBuild", Json(["applicationId": Json("shop")]));
  assert(failed["buildStatus"].get!string == "failed" && parseJsonString(failed["findings"].get!string).length == 1);
  c.engine.create(dev, "Pages", Json(["applicationId": Json("shop"), "name": Json("Home"), "pageType": Json("list")]));
  auto build = c.engine.invoke(dev, "StartBuild", Json(["applicationId": Json("shop"), "version": Json("1.1.0")]));
  assert(build["buildStatus"].get!string == "succeeded" && build["artifactBytes"].get!long > 0 && build["warnings"].get!long == 1,
    build.toString);
  auto deployed = c.engine.invoke(dev, "DeployBuild", Json(["id": build["id"]]));
  assert(deployed["deployStatus"].get!string == "deployed" && deployed["lastDeployAt"].type == Json.Type.string);
  assert(c.engine.query(viewer, "Builds", ["$filter": "buildStatus eq 'failed'"]).total == 1);
  auto listed = c.engine.query(viewer, "Pages", ["$filter": "applicationId eq 'shop'"]);
  assert(listed.total == 1 && listed.rows[0]["applicationName"].get!string == "Shop");
  assert(status(() { c.engine.query(dev, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["applications"].get!long == 1 && stats["builds"].get!long == 2 && stats["failedBuildsLast24h"].get!long == 1
      && stats["publishedApplications"].get!long == 1, stats.toString);
  assert(stats["successRatePercent"].get!long == 50, stats.toString);

  // German messages: diagnostics and errors
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  assert(c.engine.read(viewer, "Builds", failed["id"].get!string)["findings"].get!string.canFind("keine Seiten"));
  try {
    c.engine.create(dev, "Applications", Json(["name": Json("Shop")]));
    assert(false);
  } catch (EntitySetException e) {
    assert(e.status == 409, e.msg);
  } catch (BuildAppsException e) {
    assert(e.kind == BuildAppsErrorKind.conflict && e.localized("de").length > 0);
  }
}

/// Notifications (failed builds, outdated builds, changes of others) and the central search.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto dana = as("dana", "Design");
    applications.create(createCommand(t, dana, "shop", app("Web Shop")));
    builds.start(buildOf("shop", dana));
    assert(!notifications.list(t, as("dana", "Read"), "en").any!(n => n.kind == "change"), "not the own changes");
    auto notes = notifications.list(t, as("vic", "Read"), "de");
    assert(notes.any!(n => n.kind == "buildFailed" && n.targetType == "build"), notes.map!(n => n.kind).array.to!string);
    assert(notes.any!(n => n.kind == "change" && n.targetType == "application" && n.targetId == "shop"), "changes of others");
    pages.create(createCommand(t, dana, "home", page("shop", "Home", "")));
    notes = notifications.list(t, as("vic", "Read"), "en");
    assert(notes.any!(n => n.kind == "notBuilt") && !notes.any!(n => n.kind == "buildFailed"));
    assert(notes.any!(n => n.title == "Page created: Home (Web Shop)"), notes.map!(n => n.title).array.to!string);

    auto hits = search.search(t, "shop", 10, as("vic", "Read"));
    assert(hits.length >= 2 && hits[0].type == "application", hits.map!(x => x.title).array.to!string);
    assert(hits.any!(x => x.type == "build"));
    auto found = search.search(t, "home", 10, as("vic", "Read"));
    assert(found[0].type == "page" && found[0].applicationId == "shop");
    assert(!search.search(t, "admin", 10, as("vic", "Read")).any!(x => x.type == "role"));
    assert(search.search(t, "admin", 10, as("root", "Admin")).any!(x => x.type == "role"));
    assert(search.search(TenantId("other"), "shop", 10, as("vic", "Read")).length == 0, "the own tenant only");
  }
}

/// Demo content, the capabilities and the housekeeping of builds and the audit log.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"), clock.now);
  assert(r.applications == 3 && r.components == 9 && r.builds == 3, resultJson(r).toString);
  assert(failsWith(BuildAppsErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo"), clock.now); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.publishedApplications == 1 && s.failedApplications == 1 && s.deployedBuilds == 1 && s.incompleteConnections == 1, s.to!string);
  assert(s.buildsLast24h == 3 && s.successRatePercent == 66, s.to!string);
  auto portal = c.ports.applications.get(t, ApplicationId("supplier-portal"), system);
  assert(portal.buildState == BuildState.succeeded && portal.warnings == 2, portal.to!string);
  auto caps = capabilitiesJson("memory", "jwt", c.config.policy);
  assert(caps["builtInRoles"].length == 4, caps.toString);
  // the retention spares the released and the last builds
  auto old = c.ports.builds.start(buildOf("supplier-portal", system));
  clock.advance(100 * 86_400);
  c.ports.builds.start(buildOf("supplier-portal", system));
  auto h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.builds == 2 && h.logEntries > 0, resultJson(h).toString);
  assert(!c.ports.builds.list(t, system).any!(b => b.id == old.id) && c.ports.builds.list(t, system).length == 3);
}
