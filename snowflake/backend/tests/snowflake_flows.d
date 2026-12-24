/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: accounts and what lives in
/// them (state machines, deletion rules), provisioning requests, tenants
/// (onboarding, plan quotas, suspension, offboarding), the scopes (Read /
/// Operate / Manage / Admin), the built-in login (users, roles, profile,
/// password, locks), the OData engine with scope enforcement, notifications,
/// the central search, demo content, housekeeping and every storage backend
/// (MongoDB only with SNOWFLAKE_TEST_MONGO_URI).
module backend.tests.snowflake_flows;

import std.algorithm : any, canFind, map;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.snowflake;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private SnowflakeContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new SnowflakeContainer(loadSnowflakeConfig(o, "/nonexistent"), storage,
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

private AccountInput account(string name) {
  AccountInput i;
  i.name = name;
  i.region = "aws-eu-central-1";
  i.adminEmail = "admin@example.com";
  return i;
}

private ConnectorInput connector(string accountId, string name) {
  ConnectorInput i;
  i.accountId = accountId;
  i.name = name;
  return i;
}

private WarehouseInput warehouse(string accountId, string name, string size = "Small", int autoSuspend = 300) {
  WarehouseInput i;
  i.accountId = accountId;
  i.name = name;
  i.size = size;
  i.autoSuspend = autoSuspend;
  return i;
}

private DatabaseInput database(string accountId, string name, int retention = 7) {
  DatabaseInput i;
  i.accountId = accountId;
  i.name = name;
  i.retentionDays = retention;
  return i;
}

private ShareInput share(string accountId, string connectorId, string name) {
  ShareInput i;
  i.accountId = accountId;
  i.connectorId = connectorId;
  i.shareName = name;
  i.dataProductId = "sap.s4com:" ~ name ~ ":v1";
  i.tableCount = 3;
  return i;
}

private RequestInput request(string name) {
  RequestInput i;
  i.accountName = name;
  i.region = "aws-eu-central-1";
  i.adminEmail = "admin@example.com";
  i.adminFirstName = "Ada";
  i.adminLastName = "Admin";
  return i;
}

private alias Kind = SnowflakeErrorKind;

/// Accounts, connectors, warehouses, databases, shares, roles, requests — on any storage.
private void accountFlow(SnowflakeContainer c) {
  auto manager = as("mia", "Manage");
  auto operator = as("otto", "Operate");
  with (c.ports) {
    auto a = accounts.create(createCommand(t, manager, "main", account("Main")));
    assert(a.status == AccountStatus.pending);
    warehouses.create(createCommand(t, manager, "wh", warehouse("main", "ETL_WH", "Large")));
    assert(failsWith(Kind.ruleViolation, () { warehouses.start(t, SnowflakeWarehouseId("wh"), operator); }), "account pending");
    a = accounts.activate(t, a.id, "https://main.snowflakecomputing.com", "", manager);
    assert(a.status == AccountStatus.active && a.activatedAt > 0 && a.organizationUrl.canFind("main."));
    assert(warehouses.start(t, SnowflakeWarehouseId("wh"), operator).credits == 8);

    // connector and share
    connectors.create(createCommand(t, manager, "bdc", connector("main", "BDC")));
    shares.create(createCommand(t, manager, "orders", share("main", "bdc", "ORDERS")));
    auto orders = DataProductShareId("orders");
    assert(failsWith(Kind.ruleViolation, () { shares.sync(t, orders, operator); }), "the connector is not enrolled");
    assert(connectors.enroll(t, ZerocopyConnectorId("bdc"), "bdc-1", manager).bdcTenantId == "bdc-1");
    auto s = shares.sync(t, orders, operator);
    assert(s.status == ShareStatus.active && s.lastSyncAt > 0 && s.sharedAt > 0);
    assert(failsWith(Kind.ruleViolation, () { connectors.remove(t, ZerocopyConnectorId("bdc"), manager); }), "used by a share");
    connectors.revoke(t, ZerocopyConnectorId("bdc"), manager);
    assert(shares.get(t, orders, system).status == ShareStatus.revoked, "revoked with its connector");

    // database: drop and restore
    databases.create(createCommand(t, manager, "sales", database("main", "SALES")));
    auto sales = SnowflakeDatabaseId("sales");
    assert(failsWith(Kind.ruleViolation, () { databases.restore(t, sales, manager); }), "not dropped");
    assert(databases.drop(t, sales, manager).isDropped);
    auto d = databases.restore(t, sales, manager);
    assert(d.status == DatabaseStatus.active && d.droppedAt == 0);

    // roles inside the account
    SnowflakeRoleInput ri;
    ri.accountId = "main";
    ri.name = "ANALYST";
    ri.privileges = ["select", "USAGE"];
    auto role = snowflakeRoles.create(createCommand(t, manager, "analyst", ri));
    assert(role.privileges.canFind("SELECT") && role.privileges.canFind("USAGE"), role.privileges.to!string);
    ri.name = "X";
    ri.privileges = ["FLY"];
    assert(failsWith(Kind.invalid, () { snowflakeRoles.create(createCommand(t, manager, "x", ri)); }));

    // names, references and account of children
    assert(failsWith(Kind.conflict, () { accounts.create(createCommand(t, manager, "main2", account("MAIN"))); }));
    assert(failsWith(Kind.notFound, () { databases.create(createCommand(t, manager, "y", database("nope", "Y"))); }));
    DatabaseInput moved;
    moved.accountId = "other";
    assert(failsWith(Kind.invalid, () { databases.update(updateCommand(t, manager, "sales", moved, "accountId")); }));

    // an account cannot be deleted while in use; suspending it stops its warehouses
    assert(failsWith(Kind.ruleViolation, () { accounts.remove(t, a.id, manager); }));
    accounts.suspend(t, a.id, manager);
    assert(warehouses.get(t, SnowflakeWarehouseId("wh"), system).status == WarehouseStatus.suspended);

    // requests
    auto q = requests.create(createCommand(t, operator, "q1", request("Marketing"))).id;
    assert(requests.process(t, q, manager).status == ProvisioningStatus.processing);
    auto done = requests.complete(t, q, "", manager);
    assert(done.status == ProvisioningStatus.completed && done.completedAt > 0);
    auto created = accounts.get(t, done.resultAccountId, system);
    assert(created.name == "Marketing" && created.status == AccountStatus.pending);
    assert(failsWith(Kind.ruleViolation, () { requests.fail(t, q, "late", manager); }), "completed is final");
    auto q2 = requests.create(createCommand(t, operator, "q2", request("Finance"))).id;
    assert(requests.fail(t, q2, "no entitlement", manager).errorMessage == "no entitlement");
    auto q3 = requests.create(createCommand(t, operator, "q3", request("Sales"))).id;
    assert(requests.cancel(t, q3, operator).status == ProvisioningStatus.cancelled);

    // deleting the idle account removes everything in it
    accounts.remove(t, a.id, manager);
    assert(warehouses.list(t, system).length == 0 && shares.list(t, system).length == 0 && databases.list(t, system).length == 0
        && connectors.list(t, system).length == 0 && snowflakeRoles.list(t, system).length == 0, "cascade");
    assert(accounts.list(t, system).length == 1);
  }
}

unittest {
  auto c = newContainer();
  accountFlow(c);
  foreach (e; ["account.created", "account.activated", "account.suspended", "account.deleted", "warehouse.started",
      "connector.enrolled", "connector.revoked", "share.synchronized", "database.dropped", "database.restored",
      "snowflakeRole.created", "request.processing", "request.completed", "request.failed", "request.cancelled"])
    assert(c.audit.types.canFind(e), e ~ " in " ~ c.audit.types.to!string);
  // every reported change has a text in both languages
  foreach (e; c.audit.types)
    if (!e.startsWith("role.") && !e.startsWith("tenant.") && !e.startsWith("service."))
      assert(catalogText("de", "change." ~ e) != "change." ~ e, e);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-snowflake-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  accountFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  auto sqlite = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  accountFlow(sqlite);
  sqlite.ports.accounts.create(createCommand(t, system, "kept", account("Kept")));
  // a second process (CLI next to the server) sees the same data
  auto other = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  assert(other.ports.accounts.list(t, system).length == 2);

  auto mongoUri = () @trusted { return environment.get("SNOWFLAKE_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_snowflake_test_" ~ randomUUID.toString[0 .. 8];
    accountFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Scopes: Read reads, Operate runs warehouses and shares, Manage maintains.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto viewer = as("vic", "Read");
    auto operator = as("otto", "Operate");
    auto manager = as("mia", "Manage");
    assert(failsWith(Kind.forbidden, () { accounts.create(createCommand(t, operator, "a", account("A"))); }));
    accounts.create(createCommand(t, manager, "a", account("A")));
    auto a = SnowflakeAccountId("a");
    assert(failsWith(Kind.forbidden, () { accounts.activate(t, a, "", "", operator); }));
    accounts.activate(t, a, "", "", manager);
    assert(failsWith(Kind.forbidden, () { warehouses.create(createCommand(t, operator, "w", warehouse("a", "W"))); }));
    warehouses.create(createCommand(t, manager, "w", warehouse("a", "W")));
    auto w = SnowflakeWarehouseId("w");
    assert(failsWith(Kind.forbidden, () { warehouses.start(t, w, viewer); }));
    warehouses.start(t, w, operator);
    assert(failsWith(Kind.forbidden, () { accounts.suspend(t, a, operator); }));
    assert(accounts.list(t, viewer).length == 1 && warehouses.get(t, w, viewer).status == WarehouseStatus.started);
    assert(failsWith(Kind.forbidden, () { requests.create(createCommand(t, viewer, "q", request("Q"))); }));
    auto q = requests.create(createCommand(t, operator, "q", request("Q"))).id;
    assert(failsWith(Kind.forbidden, () { requests.process(t, q, operator); }));
    assert(failsWith(Kind.forbidden, () { requests.cancel(t, q, as("olga", "Operate")); }), "only the own request");
    requests.cancel(t, q, operator);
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
    i.maxAccounts = 1;
    tenants.create(createCommand(provider, admin, "acme", i));
    assert(failsWith(Kind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(failsWith(Kind.ruleViolation, () { seedDemoData(c.ports, acme, UserId("demo")); }));
    assert(accounts.list(acme, system).length == 0, "the demo content is refused as a whole");
    assert(tenants.quotaOf(acme).accounts == 1 && tenants.quotaOf(acme).warehouses == 5);
    accounts.create(createCommand(acme, system, "a", account("A")));
    assert(failsWith(Kind.ruleViolation, () { accounts.create(createCommand(acme, system, "b", account("B"))); }), "quota");
    auto q = requests.create(createCommand(acme, system, "q", request("C"))).id;
    assert(failsWith(Kind.ruleViolation, () { requests.complete(acme, q, "", system); }), "requests respect the quota");
    foreach (n; 0 .. 5)
      warehouses.create(createCommand(acme, system, "w" ~ n.to!string, warehouse("a", "W" ~ n.to!string)));
    assert(failsWith(Kind.ruleViolation, () { warehouses.create(createCommand(acme, system, "w5", warehouse("a", "W5"))); }));
    assert(failsWith(Kind.notFound, () { accounts.get(t, SnowflakeAccountId("a"), system); }), "tenants are isolated");
    accounts.create(createCommand(t, system, "a", account("A")));
    assert(accounts.list(t, system).length == 1, "the same id in another tenant");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).accountQuota == 1);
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
    assert(accounts.list(acme, system).length == 0 && warehouses.list(acme, system).length == 0
        && requests.list(acme, system).length == 0 && users.listUsers(acme).length == 0, "offboarded");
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
  r.roles = ["AccountManager"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(SnowflakeErrorKind.invalid, () { c.ports.users.createUser(r); }));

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
  assert(failsWith(SnowflakeErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "developer password";
  pw.newPassword = "developer password";
  assert(failsWith(SnowflakeErrorKind.invalid, () { c.ports.authentication.changePassword(pw); }) || failsWith(
      SnowflakeErrorKind.ruleViolation, () { c.ports.authentication.changePassword(pw); }), "a new password");
  pw.newPassword = "a new developer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new developer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(SnowflakeErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new developer password";
  assert(failsWith(SnowflakeErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dana"), notes.map!(n => n.kind).array.to!string);
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(SnowflakeErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(SnowflakeErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(SnowflakeErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("AccountManager"), Caller.system); }));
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

  auto body_ = Json(["id": Json("main"), "name": Json("Main"), "region": Json("aws-eu-central-1"),
      "adminEmail": Json("a@example.com"), "metadata": Json(`{"costCenter": "4711"}`)]);
  assert(status(() { c.engine.create(operator, "Accounts", body_); }) == 403);
  auto row = c.engine.create(manager, "Accounts", body_);
  assert(row["status"].get!string == "pending" && row["warehouses"].get!long == 0, row.toString);
  assert(status(() { c.engine.create(manager, "Accounts", Json(["name": Json("Y"), "color": Json("red")])); }) == 400,
    "unknown properties");
  assert(status(() { c.engine.invoke(operator, "ActivateAccount", id("main")); }) == 403);
  assert(c.engine.invoke(manager, "ActivateAccount", id("main"))["status"].get!string == "active");
  auto w = c.engine.create(manager, "Warehouses", Json(["id": Json("wh"), "accountId": Json("main"), "name": Json("WH"),
      "size": Json("Medium")]));
  assert(w["status"].get!string == "suspended" && w["accountName"].get!string == "Main" && w["autoSuspend"].get!long == 300,
    w.toString);
  assert(status(() { c.engine.invoke(viewer, "StartWarehouse", id("wh")); }) == 403);
  assert(c.engine.invoke(operator, "StartWarehouse", id("wh"))["creditsPerHour"].get!long == 4);
  assert(status(() { c.engine.invoke(operator, "StartWarehouse", id("wh")); }) == 422, "already started");
  auto r = c.engine.create(manager, "SnowflakeRoles", Json(["accountId": Json("main"), "name": Json("ANALYST"),
      "privileges": Json([Json("USAGE"), Json("SELECT")])]));
  assert(r["privilegesText"].get!string.canFind("SELECT"), r.toString);
  auto account = c.engine.read(viewer, "Accounts", "main");
  assert(account["runningWarehouses"].get!long == 1 && account["creditsPerHour"].get!long == 4
      && account["snowflakeRoles"].get!long == 1, account.toString);
  assert(c.engine.query(viewer, "Warehouses", ["$filter": "accountId eq 'main' and status eq 'started'"]).total == 1);
  c.engine.create(operator, "ProvisioningRequests", Json(["id": Json("q"), "accountName": Json("New"),
      "region": Json("aws-eu-central-1"), "adminEmail": Json("a@example.com"), "adminFirstName": Json("Ada"),
      "adminLastName": Json("Admin")]));
  auto done = c.engine.invoke(manager, "CompleteRequest", id("q"));
  assert(done["status"].get!string == "completed" && done["resultAccountName"].get!string == "New", done.toString);
  assert(status(() { c.engine.query(manager, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["accounts"].get!long == 2 && stats["activeAccounts"].get!long == 1 && stats["creditsPerHour"].get!long == 4,
    stats.toString);

  // German messages
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(manager, "Accounts", body_);
    assert(false);
  } catch (EntitySetException e) {
    assert(e.status == 409 && e.msg.canFind("existiert bereits"), e.msg);
  } catch (SnowflakeException e) {
    assert(e.kind == Kind.conflict && e.localized("de").length > 0);
  }
}

/// Notifications (errors, waiting requests, stale shares, changes of others) and the central search.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  with (c.ports) {
    auto manager = as("mia", "Manage");
    auto viewer = as("vic", "Read");
    accounts.create(createCommand(t, manager, "main", account("Main")));
    accounts.activate(t, SnowflakeAccountId("main"), "", "", manager);
    warehouses.create(createCommand(t, manager, "etl", warehouse("main", "ETL_WH", "Small", 0)));
    warehouses.start(t, SnowflakeWarehouseId("etl"), manager);
    shares.create(createCommand(t, manager, "orders", share("main", "", "ORDERS")));
    shares.sync(t, DataProductShareId("orders"), manager);
    requests.create(createCommand(t, as("otto", "Operate"), "q", request("Marketing")));
    assert(!notifications.list(t, manager, "en").any!(n => n.kind == "change" && n.targetId == "etl"), "not the own changes");
    assert(notifications.list(t, manager, "en").any!(n => n.kind == "requestsPending"));
    auto notes = notifications.list(t, viewer, "de");
    assert(!notes.any!(n => n.kind == "requestsPending"), "for managers only");
    assert(notes.any!(n => n.kind == "warehousesAlwaysOn"), notes.map!(n => n.kind).array.to!string);
    assert(notes.any!(n => n.title == "Warehouse gestartet: ETL_WH (Main)"), notes.map!(n => n.title).array.to!string);
    clock.advance(3 * 86_400);
    assert(notifications.list(t, viewer, "en").any!(n => n.kind == "sharesStale"));
    ShareInput broken;
    broken.status = "error";
    shares.update(updateCommand(t, manager, "orders", broken, "status"));
    notes = notifications.list(t, viewer, "en");
    assert(notes[0].kind == "shareError" && notes[0].title == "Data product share 'ORDERS' reports an error"
        && notes[0].targetId == "orders", notes[0].title);

    assert(search.search(t, "main", 10, viewer)[0].type == "account");
    assert(search.search(t, "etl", 10, viewer).any!(x => x.type == "warehouse" && x.accountId == "main"));
    assert(search.search(t, "sap.s4com", 10, viewer).any!(x => x.type == "share"));
    assert(!search.search(t, "administrator", 10, viewer).any!(x => x.type == "role"));
    assert(search.search(t, "administrator", 10, as("root", "Admin")).any!(x => x.type == "role"));
    assert(search.search(TenantId("other"), "main", 10, viewer).length == 0, "the own tenant only");
  }
}

/// Demo content, the capabilities and the housekeeping (expired databases, retention).
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"), clock.now);
  assert(r.accounts == seedAccounts && r.warehouses == seedWarehouses && r.connectors == 3 && r.warehouses == 5 && r.databases == 4 && r.shares == 4
      && r.snowflakeRoles == 3 && r.requests == 4, resultJson(r).toString);
  assert(failsWith(Kind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo"), clock.now); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.accounts == 4 && s.activeAccounts == 2 && s.suspendedAccounts == 1 && s.pendingAccounts == 1, s.to!string);
  assert(s.runningWarehouses == 2 && s.creditsPerHour == 12 && s.alwaysOnWarehouses == 1, s.to!string);
  assert(s.droppedDatabases == 1 && s.shareErrors == 1 && s.activeShares == 2 && s.failedRequests == 1, s.to!string);
  auto caps = capabilitiesJson("memory", "jwt", c.config.policy);
  assert(caps["builtInRoles"].length == 4, caps.toString);
  // the dropped database is kept for its 7 days of retention
  clock.advance(5 * 86_400);
  assert(c.ports.housekeeping.run(t, UserId("system")).databases == 0);
  clock.advance(5 * 86_400);
  assert(failsWith(Kind.ruleViolation, () { c.ports.databases.restore(t, SnowflakeDatabaseId("staging-db"), system); }));
  assert(c.ports.housekeeping.run(t, UserId("system")).databases == 1);
  clock.advance(100 * 86_400);
  auto h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.requests == 2 && h.logEntries > 0, resultJson(h).toString);
  assert(c.ports.requests.list(t, system).length == 2, "open requests stay");
}
