/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: plans, instances and what
/// belongs to them (state machines, limits, deletion rules), tenants
/// (onboarding, plan quotas, suspension, offboarding), the scopes (Read /
/// Operate / Manage / Admin), the built-in login (users, roles, profile,
/// password, locks), the OData engine with scope enforcement, notifications,
/// the central search, demo content, housekeeping and every storage backend
/// (MongoDB only with POSTGRES_TEST_MONGO_URI).
module backend.tests.postgres_flows;

import std.algorithm : any, canFind, map;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.postgres;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private PostgresContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new PostgresContainer(loadPostgresConfig(o, "/nonexistent"), storage,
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

private InstanceInput instance(string name, int memory = 4) {
  InstanceInput i;
  i.name = name;
  i.region = "eu-central-1";
  i.memoryGb = memory;
  return i;
}

private BindingInput binding(string instanceId, string name, string expiresAt = "") {
  BindingInput i;
  i.instanceId = instanceId;
  i.appId = name;
  i.name = name;
  i.expiresAt = expiresAt;
  return i;
}

private DatabaseUserInput databaseUser(string instanceId, string username, string[] roles...) {
  DatabaseUserInput i;
  i.instanceId = instanceId;
  i.username = username;
  i.roles = roles.dup;
  return i;
}

private ExtensionInput extension(string instanceId, string name) {
  ExtensionInput i;
  i.instanceId = instanceId;
  i.extensionName = name;
  return i;
}

private BackupPolicyInput backup(string instanceId, string window = "04:00-05:00") {
  BackupPolicyInput i;
  i.instanceId = instanceId;
  i.backupWindow = window;
  return i;
}

/// An input whose status is set, for updateCommand(…, "status").
private TInput withStatus(TInput)(string status) {
  TInput i;
  i.status = status;
  return i;
}

private alias Kind = PostgresErrorKind;

/// Plans, instances and everything in them — on any storage.
private void instanceFlow(PostgresContainer c) {
  auto manager = as("mia", "Manage");
  auto operator = as("otto", "Operate");
  with (c.ports) {
    assert(plans.list(t, system).length == 2, "default plans");
    auto main = ServiceInstanceId("main");
    auto i = instances.create(createCommand(t, manager, "main", instance("Main")));
    assert(i.status == InstanceStatus.provisioning && i.planId.value == "standard" && i.port == 5432);
    assert(failsWith(Kind.ruleViolation, () { bindings.create(createCommand(t, manager, "shop", binding("main", "shop"))); }),
      "not active yet");
    assert(failsWith(Kind.ruleViolation, () { instances.start(t, main, operator); }), "the first activation needs Manage");
    assert(failsWith(Kind.ruleViolation, () { instances.activate(t, main, "", manager); }), "without an endpoint");
    i = instances.activate(t, main, "main.db.example.com", manager);
    assert(i.isActive && i.provisionedAt > 0 && i.host == "main.db.example.com");

    // limits of the plan; no way back in size and version
    InstanceInput change;
    change.memoryGb = 65;
    change.storageGb = 5000;
    change.multiAz = true;
    change.engineVersion = "15";
    foreach (field; ["memoryGb", "storageGb", "multiAz", "engineVersion"])
      assert(failsWith(Kind.ruleViolation, () { instances.update(updateCommand(t, manager, "main", change, field)); }), field);
    change.memoryGb = 100;
    change.storageGb = 200;
    change.engineVersion = "17";
    change.planId = "premium";
    i = instances.update(updateCommand(t, manager, "main", change, "planId", "memoryGb", "storageGb", "multiAz",
        "engineVersion"));
    assert(i.memoryGb == 100 && i.multiAz && i.engineVersion == PostgresVersion.v17);
    change.storageGb = 100;
    assert(failsWith(Kind.ruleViolation, () { instances.update(updateCommand(t, manager, "main", change, "storageGb")); }));
    change.region = "us-east-1";
    assert(failsWith(Kind.invalid, () { instances.update(updateCommand(t, manager, "main", change, "region")); }));

    // plans: not smaller than their instances, not deleted while in use
    PlanInput small;
    small.memoryGb = 64;
    assert(failsWith(Kind.ruleViolation, () { plans.update(updateCommand(t, manager, "premium", small, "memoryGb")); }));
    assert(failsWith(Kind.ruleViolation, () { plans.remove(t, ServicePlanId("premium"), manager); }));
    small.available = false;
    plans.update(updateCommand(t, manager, "standard", small, "available"));
    assert(failsWith(Kind.ruleViolation, () { instances.create(createCommand(t, manager, "late", instance("Late"))); }));
    small.available = true;
    plans.update(updateCommand(t, manager, "standard", small, "available"));

    // bindings
    auto b = bindings.create(createCommand(t, manager, "shop", binding("main", "shop", "2027-01-01")));
    assert(b.isActive && b.username.startsWith("app_") && b.expiresAt == parseIsoTime("2027-01-01"));
    assert(failsWith(Kind.conflict, () { bindings.create(createCommand(t, manager, "shop2", binding("main", "SHOP"))); }));
    assert(failsWith(Kind.ruleViolation, () {
        bindings.create(createCommand(t, manager, "old", binding("main", "old", "2020-01-01")));
      }), "expired before it starts");
    change.sslEnabled = false;
    assert(failsWith(Kind.ruleViolation, () { instances.update(updateCommand(t, manager, "main", change, "sslEnabled")); }),
      "the binding requires SSL");
    assert(failsWith(Kind.ruleViolation, () { instances.remove(t, main, manager); }), "an application is bound");
    assert(bindings.revoke(t, b.id, manager).status == BindingStatus.revoked);
    assert(failsWith(Kind.ruleViolation, () {
        bindings.update(updateCommand(t, manager, "shop", withStatus!BindingInput("active"), "status"));
      }), "revoked for good");

    // engine settings: one per instance, within plan and memory
    ConfigurationInput conf;
    conf.instanceId = "main";
    conf.auditLogLevels = ["write", "DDL"];
    assert(configurations.create(createCommand(t, manager, "conf", conf)).auditLogLevels == ["DDL", "WRITE"]);
    assert(failsWith(Kind.conflict, () { configurations.create(createCommand(t, manager, "conf2", conf)); }));
    conf.maxConnections = 6000;
    assert(failsWith(Kind.ruleViolation, () { configurations.update(updateCommand(t, manager, "conf", conf, "maxConnections")); }));
    conf.sharedBuffersMb = 200 * 1024;
    assert(failsWith(Kind.ruleViolation, () { configurations.update(updateCommand(t, manager, "conf", conf, "sharedBuffersMb")); }));

    // backups
    auto p = backupPolicies.create(createCommand(t, manager, "backup", backup("main")));
    assert(p.nextBackupAt == parseIsoTime("2026-06-01T04:00:00Z") && p.lastBackupAt == 0);
    p = backupPolicies.run(t, p.id, "", operator);
    assert(p.status == BackupStatus.succeeded && p.lastBackupAt == parseIsoTime("2026-06-01"));
    p = backupPolicies.run(t, p.id, "disk full", operator);
    assert(p.status == BackupStatus.failed && p.lastError == "disk full" && p.lastBackupAt > 0);
    p = backupPolicies.run(t, p.id, "", operator);
    assert(p.lastError == "");
    p = backupPolicies.update(updateCommand(t, manager, "backup", withStatus!BackupPolicyInput("disabled"), "status"));
    assert(p.nextBackupAt == 0 && failsWith(Kind.ruleViolation, () { backupPolicies.run(t, p.id, "", operator); }));

    // users inside the instance
    auto u = databaseUsers.create(createCommand(t, manager, "app", databaseUser("main", "app", "READWRITE", "readonly")));
    assert(u.roles == ["readonly", "readwrite"]);
    assert(failsWith(Kind.conflict, () { databaseUsers.create(createCommand(t, manager, "x", databaseUser("main", "APP", "admin"))); }));
    assert(failsWith(Kind.invalid, () { databaseUsers.create(createCommand(t, manager, "x", databaseUser("main", "x", "god"))); }));
    assert(databaseUsers.lock(t, u.id, operator).status == DatabaseUserStatus.locked);
    assert(databaseUsers.unlock(t, u.id, operator).status == DatabaseUserStatus.active);

    // extensions
    auto x = extensions.create(createCommand(t, manager, "gis", extension("main", "postgis"))).id;
    assert(extensions.disable(t, x, operator).status == ExtensionStatus.disabled);
    assert(extensions.enable(t, x, operator).status == ExtensionStatus.enabled);

    // maintenance
    MaintenanceWindowInput w;
    w.instanceId = "main";
    auto window = maintenanceWindows.create(createCommand(t, manager, "window", w)).id;
    assert(maintenanceWindows.get(t, window, system).nextMaintenanceAt == parseIsoTime("2026-06-07T02:00:00Z"));
    assert(failsWith(Kind.ruleViolation, () { maintenanceWindows.complete(t, window, operator); }), "not started");
    maintenanceWindows.start(t, window, operator);
    assert(maintenanceWindows.complete(t, window, operator).lastMaintenanceAt > 0);

    // names and references
    assert(failsWith(Kind.conflict, () { instances.create(createCommand(t, manager, "main2", instance("MAIN"))); }));
    assert(failsWith(Kind.notFound, () { extensions.create(createCommand(t, manager, "y", extension("nope", "y"))); }));
    ExtensionInput moved;
    moved.instanceId = "other";
    assert(failsWith(Kind.invalid, () { extensions.update(updateCommand(t, manager, "gis", moved, "instanceId")); }));

    // a stopped instance takes no work
    instances.stop(t, main, operator);
    assert(failsWith(Kind.ruleViolation, () { extensions.disable(t, x, operator); }));
    assert(failsWith(Kind.ruleViolation, () { maintenanceWindows.start(t, window, operator); }));
    assert(instances.start(t, main, operator).isActive);

    // deleting the instance removes everything in it
    instances.remove(t, main, manager);
    assert(bindings.list(t, system).length == 0 && configurations.list(t, system).length == 0
        && backupPolicies.list(t, system).length == 0 && databaseUsers.list(t, system).length == 0
        && extensions.list(t, system).length == 0 && maintenanceWindows.list(t, system).length == 0, "cascade");
    assert(instances.list(t, system).length == 0);
  }
}

unittest {
  auto c = newContainer();
  instanceFlow(c);
  foreach (e; ["plan.updated", "instance.created", "instance.activated", "instance.stopped", "instance.started",
      "instance.deleted", "binding.revoked", "configuration.created", "backupPolicy.succeeded", "backupPolicy.failed",
      "databaseUser.locked", "databaseUser.unlocked", "extension.enabled", "extension.disabled",
      "maintenanceWindow.started", "maintenanceWindow.completed"])
    assert(c.audit.types.canFind(e), e ~ " in " ~ c.audit.types.to!string);
  // every reported change has a text in both languages
  foreach (e; c.audit.types)
    if (!e.startsWith("role.") && !e.startsWith("tenant.") && !e.startsWith("service."))
      assert(catalogText("de", "change." ~ e) != "change." ~ e, e);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-postgres-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  instanceFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  auto sqlite = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  instanceFlow(sqlite);
  sqlite.ports.instances.create(createCommand(t, system, "kept", instance("Kept")));
  // a second process (CLI next to the server) sees the same data
  auto other = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  assert(other.ports.instances.list(t, system).length == 1);

  auto mongoUri = () @trusted { return environment.get("POSTGRES_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_postgres_test_" ~ randomUUID.toString[0 .. 8];
    instanceFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Scopes: Read reads, Operate does the daily work, Manage maintains.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto viewer = as("vic", "Read");
    auto operator = as("otto", "Operate");
    auto manager = as("mia", "Manage");
    auto a = ServiceInstanceId("a");
    assert(failsWith(Kind.forbidden, () { instances.create(createCommand(t, operator, "a", instance("A"))); }));
    instances.create(createCommand(t, manager, "a", instance("A")));
    assert(failsWith(Kind.forbidden, () { instances.activate(t, a, "a.example.com", operator); }));
    instances.activate(t, a, "a.example.com", manager);
    assert(failsWith(Kind.forbidden, () { instances.stop(t, a, viewer); }));
    instances.stop(t, a, operator);
    instances.start(t, a, operator);
    assert(failsWith(Kind.forbidden, () { bindings.create(createCommand(t, operator, "b", binding("a", "b"))); }));
    auto b = bindings.create(createCommand(t, manager, "b", binding("a", "b"))).id;
    assert(failsWith(Kind.forbidden, () { bindings.revoke(t, b, operator); }));
    auto p = backupPolicies.create(createCommand(t, manager, "p", backup("a"))).id;
    assert(failsWith(Kind.forbidden, () { backupPolicies.run(t, p, "", viewer); }));
    backupPolicies.run(t, p, "", operator);
    assert(failsWith(Kind.forbidden, () { plans.remove(t, ServicePlanId("premium"), operator); }));
    assert(instances.list(t, viewer).length == 1 && bindings.get(t, b, viewer).isActive);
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
    i.maxInstances = 1;
    tenants.create(createCommand(provider, admin, "acme", i));
    assert(failsWith(Kind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(failsWith(Kind.ruleViolation, () { seedDemoData(c.ports, acme, UserId("demo")); }));
    assert(plans.list(acme, system).length == 2, "default plans");
    assert(instances.list(acme, system).length == 0, "the demo content is refused as a whole");
    assert(tenants.quotaOf(acme).instances == 1 && tenants.quotaOf(acme).bindings == 5);
    instances.create(createCommand(acme, system, "a", instance("A")));
    assert(failsWith(Kind.ruleViolation, () { instances.create(createCommand(acme, system, "b", instance("B"))); }), "quota");
    instances.activate(acme, ServiceInstanceId("a"), "a.example.com", system);
    foreach (n; 0 .. 5)
      bindings.create(createCommand(acme, system, "b" ~ n.to!string, binding("a", "b" ~ n.to!string)));
    assert(failsWith(Kind.ruleViolation, () { bindings.create(createCommand(acme, system, "b5", binding("a", "b5"))); }));
    bindings.revoke(acme, ServiceBindingId("b0"), system);
    bindings.create(createCommand(acme, system, "b5", binding("a", "b5"))); // revoked ones do not count
    assert(failsWith(Kind.notFound, () { instances.get(t, ServiceInstanceId("a"), system); }), "tenants are isolated");
    instances.create(createCommand(t, system, "a", instance("A")));
    assert(instances.list(t, system).length == 1, "the same id in another tenant");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).instanceQuota == 1);
    TenantInput suspend;
    suspend.status = "suspended";
    tenants.update(updateCommand(provider, admin, "acme", suspend, "status"));
    assert(!tenants.isActive(acme) && statistics.compute(provider).suspendedTenants == 1);
    LoginRequest login;
    login.tenantId = acme;
    login.username = "admin";
    login.password = "acme admin password";
    assert(failsWith(Kind.unauthorized, () { authentication.login(login); }) || failsWith(Kind.forbidden,
        () { authentication.login(login); }), "suspended tenants cannot log in");
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(instances.list(acme, system).length == 0 && bindings.list(acme, system).length == 0
        && plans.list(acme, system).length == 0 && users.listUsers(acme).length == 0, "offboarded");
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
  r.roles = ["InstanceManager"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(PostgresErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "dana";
  login.password = "developer password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Operate", "Manage"], ok.scopes.to!string);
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
  assert(failsWith(PostgresErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "developer password";
  pw.newPassword = "developer password";
  assert(failsWith(PostgresErrorKind.invalid, () { c.ports.authentication.changePassword(pw); }) || failsWith(
      PostgresErrorKind.ruleViolation, () { c.ports.authentication.changePassword(pw); }), "a new password");
  pw.newPassword = "a new developer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new developer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(PostgresErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new developer password";
  assert(failsWith(PostgresErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dana"), notes.map!(n => n.kind).array.to!string);
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(PostgresErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(PostgresErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(PostgresErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("InstanceManager"), Caller.system); }));
  // a custom role
  RoleInput qa;
  qa.name = "Quality";
  qa.scopes = ["Operate"];
  auto role = c.ports.roles.create(createCommand(t, admin, "Quality", qa));
  assert(role.scopes.canFind("Read") && role.scopes.canFind("Operate"), role.scopes.to!string);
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
  RequestContext operator = viewer;
  operator.userId = "otto";
  operator.scopes = ["Read", "Operate"];
  RequestContext manager = viewer;
  manager.userId = "mia";
  manager.scopes = ["Read", "Operate", "Manage"];

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  Json id(string value) {
    return Json(["id": Json(value)]);
  }

  auto body_ = Json(["id": Json("main"), "name": Json("Main"), "region": Json("eu-central-1"), "memoryGb": Json(8)]);
  assert(status(() { c.engine.create(operator, "Instances", body_); }) == 403);
  auto row = c.engine.create(manager, "Instances", body_);
  assert(row["status"].get!string == "provisioning" && row["planName"].get!string == "Standard"
      && !row["backupEnabled"].get!bool, row.toString);
  assert(status(() { c.engine.create(manager, "Instances", Json(["name": Json("Y"), "color": Json("red")])); }) == 400,
    "unknown properties");
  auto endpoint = Json(["id": Json("main"), "host": Json("main.example.com")]);
  assert(status(() { c.engine.invoke(operator, "ActivateInstance", endpoint); }) == 403);
  assert(c.engine.invoke(manager, "ActivateInstance", endpoint)["nextStatuses"].get!string == "updating,stopped,failed");
  auto b = c.engine.create(manager, "Bindings", Json(["id": Json("shop"), "instanceId": Json("main"), "appId": Json("shop"),
      "name": Json("Shop"), "expiresAt": Json("2026-06-04T00:00:00Z")]));
  assert(b["instanceName"].get!string == "Main" && b["expiring"].get!bool && b["uri"].get!string.canFind("@main.example.com:5432/"),
    b.toString);
  b = c.engine.update(manager, "Bindings", "shop", Json(["expiresAt": Json(null)]));
  assert(b["expiresAt"].type == Json.Type.null_ && !b["expiring"].get!bool, b.toString);
  auto x = c.engine.create(manager, "Extensions", Json(["id": Json("gis"), "instanceId": Json("main"),
      "extensionName": Json("postgis"), "schema": Json("geo")]));
  assert(x["schema"].get!string == "geo" && x["status"].get!string == "enabled", x.toString);
  assert(status(() { c.engine.invoke(viewer, "DisableExtension", id("gis")); }) == 403);
  assert(c.engine.invoke(operator, "DisableExtension", id("gis"))["status"].get!string == "disabled");
  assert(status(() { c.engine.invoke(operator, "DisableExtension", id("gis")); }) == 422, "already disabled");
  auto u = c.engine.create(manager, "DatabaseUsers", Json(["instanceId": Json("main"), "username": Json("app"),
      "roles": Json([Json("readwrite"), Json("readonly")])]));
  assert(u["rolesText"].get!string == "readonly, readwrite", u.toString);
  auto main = c.engine.read(viewer, "Instances", "main");
  assert(main["bindings"].get!long == 1 && main["databaseUsers"].get!long == 1 && main["extensions"].get!long == 1, main.toString);
  assert(c.engine.query(viewer, "Extensions", ["$filter": "instanceId eq 'main' and status eq 'disabled'"]).total == 1);
  assert(status(() { c.engine.query(manager, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["instances"].get!long == 1 && stats["memoryGb"].get!long == 8 && stats["unprotectedInstances"].get!long == 1,
    stats.toString);

  // German messages
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(manager, "Instances", body_);
    assert(false);
  } catch (EntitySetException e) {
    assert(e.status == 409 && e.msg.canFind("existiert bereits"), e.msg);
  } catch (PostgresException e) {
    assert(e.kind == Kind.conflict && e.localized("de").length > 0);
  }
}

/// Notifications (failures, overdue backups, expiring bindings, changes of others) and the central search.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  with (c.ports) {
    auto manager = as("mia", "Manage");
    auto viewer = as("vic", "Read");
    bool has(const Caller who, string kind) {
      return notifications.list(t, who, "en").any!(n => n.kind == kind);
    }

    instances.create(createCommand(t, manager, "main", instance("Main")));
    instances.activate(t, ServiceInstanceId("main"), "main.example.com", manager);
    assert(has(viewer, "unprotectedInstances"));
    auto p = backupPolicies.create(createCommand(t, manager, "backup", backup("main"))).id;
    assert(!has(viewer, "unprotectedInstances") && !has(viewer, "backupsOverdue"));
    extensions.create(createCommand(t, manager, "gis", extension("main", "postgis")));
    assert(!has(manager, "change"), "not the own changes");
    auto notes = notifications.list(t, viewer, "de");
    assert(notes.any!(n => n.title == "Erweiterung angelegt: postgis (Main)"), notes.map!(n => n.title).array.to!string);
    assert(notes.any!(n => n.title == "Sicherungsrichtlinie angelegt: Main"), notes.map!(n => n.title).array.to!string);

    bindings.create(createCommand(t, manager, "shop", binding("main", "shop", "2026-06-10")));
    assert(!has(viewer, "bindingsExpiring"));
    clock.advance(3 * 86_400);
    assert(has(viewer, "bindingsExpiring") && has(viewer, "backupsOverdue"));
    backupPolicies.run(t, p, "disk full", manager);
    extensions.update(updateCommand(t, manager, "gis", withStatus!ExtensionInput("failed"), "status"));
    notes = notifications.list(t, viewer, "en");
    assert(notes[0].priority == NotificationPriority.high && notes[1].priority == NotificationPriority.high);
    assert(notes.any!(n => n.title == "Backup of 'Main' failed" && n.description == "disk full" && n.targetId == "backup"),
      notes.map!(n => n.title).array.to!string);
    assert(notes.any!(n => n.kind == "extensionFailed" && n.targetId == "gis"));
    instances.update(updateCommand(t, manager, "main", withStatus!InstanceInput("failed"), "status"));
    assert(has(viewer, "instanceFailed"));

    assert(search.search(t, "main", 10, viewer)[0].type == "instance");
    assert(search.search(t, "main", 10, viewer).any!(x => x.type == "backupPolicy"));
    assert(search.search(t, "postgis", 10, viewer).any!(x => x.type == "extension" && x.instanceId == "main"));
    assert(search.search(t, "premium", 10, viewer)[0].type == "plan");
    assert(!search.search(t, "administrator", 10, viewer).any!(x => x.type == "role"));
    assert(search.search(t, "administrator", 10, as("root", "Admin")).any!(x => x.type == "role"));
    assert(search.search(TenantId("other"), "main", 10, viewer).length == 0, "the own tenant only");
  }
}

/// Demo content, the capabilities and the housekeeping (expiry, retention, missed maintenance).
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"), clock.now);
  assert(r.instances == seedInstances && r.bindings == seedBindings && r.configurations == 3 && r.backupPolicies == 3
      && r.databaseUsers == 5 && r.extensions == 4 && r.maintenanceWindows == 3, resultJson(r).toString);
  assert(failsWith(Kind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo"), clock.now); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.instances == 5 && s.activeInstances == 3 && s.stoppedInstances == 1 && s.provisioningInstances == 1, s.to!string);
  assert(s.memoryGb == 176 && s.storageGb == 3370 && s.unprotectedInstances == 1 && s.failedBackups == 1, s.to!string);
  assert(s.activeBindings == 5 && s.expiringBindings == 1 && s.lockedDatabaseUsers == 1 && s.failedExtensions == 1, s.to!string);
  auto caps = capabilitiesJson("memory", "jwt", c.config.policy);
  assert(caps["builtInRoles"].length == 4, caps.toString);
  // the audit binding ends after five days; missed maintenance moves on
  clock.advance(4 * 86_400);
  assert(c.ports.housekeeping.run(t, UserId("system")).expiredBindings == 0);
  clock.advance(6 * 86_400);
  auto h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.expiredBindings == 1 && h.movedWindows > 0 && h.removedBindings == 0, resultJson(h).toString);
  assert(c.ports.bindings.get(t, ServiceBindingId("audit-2026"), system).status == BindingStatus.expired);
  foreach (w; c.ports.maintenanceWindows.list(t, system))
    assert(w.nextMaintenanceAt > clock.now, w.id.value);
  assert(c.audit.types.canFind("binding.expired"));
  clock.advance(100 * 86_400);
  h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.removedBindings == 1 && h.logEntries > 0, resultJson(h).toString);
  assert(c.ports.bindings.list(t, system).length == 4, "active bindings stay");
}
