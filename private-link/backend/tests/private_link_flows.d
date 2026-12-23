/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: service instances,
/// private endpoints (request, approval, rejection, state machine, address
/// rules) and bindings (resolution, revocation, references), suspension,
/// tenants (onboarding, plan quotas, suspension, offboarding), the scopes
/// (Read / Bind / Manage / Admin), the built-in login (users, roles,
/// profile, password, locks), the OData engine with scope enforcement,
/// notifications, the central search, demo content, housekeeping, the file
/// storage (rights, limits, offboarding) and every
/// storage backend (MongoDB only with PRIVATE_LINK_TEST_MONGO_URI).
module backend.tests.private_link_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.private_link;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";
private enum string azureSql = "/subscriptions/1/resourceGroups/rg/providers/Microsoft.Sql/servers/orders";

/// A container over the storage with the built-in login (fast hashing).
private PrivateLinkContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new PrivateLinkContainer(loadPrivateLinkConfig(o, "/nonexistent"), storage,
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

private InstanceInput instance(string name, string plan = "standard") {
  InstanceInput i;
  i.name = name;
  i.iaasProvider = "azure";
  i.resourceId = azureSql;
  i.region = "westeurope";
  i.plan = plan;
  return i;
}

private EndpointInput endpoint(string instanceId, string name) {
  EndpointInput i;
  i.serviceInstanceId = instanceId;
  i.name = name;
  return i;
}

private BindingInput binding(string instanceId, string applicationId) {
  BindingInput i;
  i.serviceInstanceId = instanceId;
  i.applicationId = applicationId;
  return i;
}

private ApproveEndpointRequest approval(string id, Caller caller) {
  return ApproveEndpointRequest(t, caller, id, "10.0.4.12", "orders.privatelink.database.windows.net", 1433, "pe-1", "");
}

/// Request, approve and activate an endpoint, bind, revoke and delete — on any storage.
private void connectivityFlow(PrivateLinkContainer c) {
  auto net = as("nina", "Manage");
  auto dev = as("dev", "Bind");
  with (c.ports) {
    auto i = instances.create(createCommand(t, net, "sql", instance("Orders DB")));
    assert(i.status == InstanceStatus.pending && i.region == "westeurope");
    auto e = endpoints.create(createCommand(t, net, "pe", endpoint("sql", "pe-orders")));
    assert(e.status == EndpointStatus.pendingAcceptance && e.iaasProvider == IaasProvider.azure && e.region == "westeurope");
    assert(instances.get(t, i.id, system).status == InstanceStatus.provisioning);
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { bindings.create(createCommand(t, dev, "", binding("sql", "app-1"))); }),
      "not ready yet");
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () {
        endpoints.changeStatus(t, e.id, "ready", "", net);
      }), "approval first");
    e = endpoints.approve(approval("pe", net));
    assert(e.status == EndpointStatus.approved && e.approvedAt > 0 && e.hasAddress);
    e = endpoints.changeStatus(t, e.id, "ready", "DNS ok", net);
    auto sql = instances.get(t, i.id, system);
    assert(sql.status == InstanceStatus.ready && sql.privateEndpointId == e.id, sql.to!string);
    assert(instances.resolve(t, i.id, as("vic", "Read")).hostname == "orders.privatelink.database.windows.net");

    auto b = bindings.create(createCommand(t, dev, "", binding("sql", "app-1")));
    assert(b.isActive && b.port == 1433 && b.privateEndpointId == e.id && b.name == "app-1");
    assert(failsWith(PrivateLinkErrorKind.conflict, () { bindings.create(createCommand(t, dev, "", binding("sql", "app-1"))); }),
      "one active binding per application");
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { instances.remove(t, i.id, net); }), "still bound");
    EndpointInput moved;
    moved.port = 1444;
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () {
        endpoints.update(updateCommand(t, net, "pe", moved, "port"));
      }), "the address of a bound endpoint is fixed");
    bindings.revoke(t, b.id, dev);
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { bindings.revoke(t, b.id, dev); }));
    bindings.create(createCommand(t, dev, "", binding("sql", "app-1"))); // bound again
    bindings.revoke(t, bindings.list(t, system).filter!(x => x.isActive).front.id, dev);
    instances.remove(t, i.id, net);
    assert(endpoints.list(t, system).length == 0 && bindings.list(t, system).length == 0, "cascade");
  }
}

unittest {
  auto c = newContainer();
  connectivityFlow(c);
  foreach (e; ["instance.created", "endpoint.created", "endpoint.approved", "endpoint.statusChanged", "binding.created",
      "binding.revoked", "instance.deleted"])
    assert(c.audit.types.canFind(e), e ~ " in " ~ c.audit.types.to!string);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-private-link-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  connectivityFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  auto sqlite = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  connectivityFlow(sqlite);
  sqlite.ports.instances.create(createCommand(t, system, "kept", instance("Kept")));
  // a second process (CLI next to the server) sees the same data
  auto other = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  assert(other.ports.instances.list(t, system).length == 1);

  auto mongoUri = () @trusted { return environment.get("PRIVATE_LINK_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_private_link_test_" ~ randomUUID.toString[0 .. 8];
    connectivityFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Rules: names, provider resources, plans, address ranges, rejection and resubmission, suspension.
unittest {
  auto c = newContainer();
  auto net = as("nina", "Manage");
  with (c.ports) {
    instances.create(createCommand(t, net, "sql", instance("Orders DB")));
    assert(failsWith(PrivateLinkErrorKind.conflict, () { instances.create(createCommand(t, net, "sql2", instance("orders db"))); }));
    auto wrong = instance("AWS");
    wrong.iaasProvider = "aws";
    assert(failsWith(PrivateLinkErrorKind.invalid, () { instances.create(createCommand(t, net, "aws", wrong)); }),
      "an Azure resource id is no AWS id");
    InstanceInput other;
    other.resourceId = "/subscriptions/2/resourceGroups/rg/providers/Microsoft.Sql/servers/x";
    assert(failsWith(PrivateLinkErrorKind.invalid, () { instances.update(updateCommand(t, net, "sql", other, "resourceId")); }),
      "the resource is fixed");
    endpoints.create(createCommand(t, net, "pe", endpoint("sql", "pe-a")));
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { endpoints.create(createCommand(t, net, "pe2", endpoint("sql", "pe-b"))); }),
      "standard: one endpoint");
    auto pub = endpoint("sql", "pe-public");
    pub.privateIpAddress = "52.10.0.1";
    instances.create(createCommand(t, net, "big", instance("Big", "premium")));
    pub.serviceInstanceId = "big";
    assert(failsWith(PrivateLinkErrorKind.invalid, () { endpoints.create(createCommand(t, net, "pub", pub)); }), "public address");
    endpoints.create(createCommand(t, net, "big-a", endpoint("big", "pe-a")));
    endpoints.create(createCommand(t, net, "big-b", endpoint("big", "pe-b")));
    InstanceInput downgrade;
    downgrade.plan = "standard";
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { instances.update(updateCommand(t, net, "big", downgrade, "plan")); }));

    // approval needs an address; rejection and a new request
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () {
        endpoints.approve(ApproveEndpointRequest(t, net, "pe", "", "", 0, "", ""));
      }));
    endpoints.reject(t, PrivateEndpointId("pe"), "not on the accept list", net);
    assert(instances.get(t, ServiceInstanceId("sql"), system).status == InstanceStatus.failed);
    endpoints.changeStatus(t, PrivateEndpointId("pe"), "pendingAcceptance", "accept list extended", net);
    endpoints.approve(approval("pe", net));
    endpoints.changeStatus(t, PrivateEndpointId("pe"), "ready", "", net);
    endpoints.changeStatus(t, PrivateEndpointId("pe"), "disconnected", "route deleted", net);
    assert(instances.get(t, ServiceInstanceId("sql"), system).status == InstanceStatus.provisioning);
    endpoints.changeStatus(t, PrivateEndpointId("pe"), "ready", "", net);

    // suspension: no new bindings, no resolution, endpoints unchanged
    instances.suspend(t, ServiceInstanceId("sql"), "maintenance", net);
    assert(instances.get(t, ServiceInstanceId("sql"), system).status == InstanceStatus.suspended);
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { bindings.create(createCommand(t, system, "", binding("sql", "a"))); }));
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { instances.resolve(t, ServiceInstanceId("sql"), system); }));
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { instances.suspend(t, ServiceInstanceId("sql"), "", net); }));
    auto resumed = instances.resume(t, ServiceInstanceId("sql"), net);
    assert(resumed.status == InstanceStatus.ready && resumed.statusMessage == "");
    // deleting the endpoint takes the instance back to pending
    endpoints.remove(t, PrivateEndpointId("pe"), net);
    assert(instances.get(t, ServiceInstanceId("sql"), system).status == InstanceStatus.pending);
  }
}

/// Scopes: Read reads, Bind binds, Manage maintains instances and endpoints.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto viewer = as("vic", "Read");
    auto dev = as("dev", "Bind");
    auto net = as("nina", "Manage");
    assert(failsWith(PrivateLinkErrorKind.forbidden, () { instances.create(createCommand(t, dev, "sql", instance("Orders DB"))); }));
    instances.create(createCommand(t, net, "sql", instance("Orders DB")));
    endpoints.create(createCommand(t, net, "pe", endpoint("sql", "pe")));
    assert(failsWith(PrivateLinkErrorKind.forbidden, () { endpoints.approve(approval("pe", dev)); }));
    endpoints.approve(approval("pe", net));
    endpoints.changeStatus(t, PrivateEndpointId("pe"), "ready", "", net);
    assert(failsWith(PrivateLinkErrorKind.forbidden, () { bindings.create(createCommand(t, viewer, "", binding("sql", "a"))); }));
    auto b = bindings.create(createCommand(t, dev, "", binding("sql", "a")));
    assert(instances.list(t, viewer).length == 1 && bindings.get(t, b.id, viewer).isActive);
    assert(failsWith(PrivateLinkErrorKind.forbidden, () { bindings.revoke(t, b.id, viewer); }));
    assert(failsWith(PrivateLinkErrorKind.forbidden, () { instances.suspend(t, ServiceInstanceId("sql"), "", dev); }));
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
    i.maxInstances = 2;
    tenants.create(createCommand(provider, admin, "acme", i));
    assert(failsWith(PrivateLinkErrorKind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(tenants.quotaOf(acme).instances == 2 && tenants.quotaOf(acme).bindings == 10);
    auto a = instance("A");
    instances.create(createCommand(acme, system, "a", a));
    a.name = "B";
    instances.create(createCommand(acme, system, "b", a));
    a.name = "C";
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { instances.create(createCommand(acme, system, "c", a)); }), "quota");
    assert(failsWith(PrivateLinkErrorKind.notFound, () { instances.get(t, ServiceInstanceId("a"), system); }), "tenants are isolated");
    instances.create(createCommand(t, system, "a", instance("A")));
    assert(instances.list(t, system).length == 1, "the same id in another tenant");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).instanceQuota == 2);
    TenantInput suspend;
    suspend.status = "suspended";
    tenants.update(updateCommand(provider, admin, "acme", suspend, "status"));
    assert(!tenants.isActive(acme) && statistics.compute(provider).suspendedTenants == 1);
    LoginRequest login;
    login.tenantId = acme;
    login.username = "admin";
    login.password = "acme admin password";
    assert(failsWith(PrivateLinkErrorKind.unauthorized, () { authentication.login(login); }) || failsWith(PrivateLinkErrorKind.forbidden,
        () { authentication.login(login); }), "suspended tenants cannot log in");
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(instances.list(acme, system).length == 0 && users.listUsers(acme).length == 0, "offboarded");
  }
}

/// The binding quota of a plan counts active bindings only.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  with (c.ports) {
    TenantInput i;
    i.name = "Tiny";
    i.plan = "free";
    i.adminPassword = "tiny admin password";
    i.maxBindings = 1;
    tenants.create(createCommand(TenantId("default"), as("root", "Admin"), "tiny", i));
    auto tiny = TenantId("tiny");
    instances.create(createCommand(tiny, system, "sql", instance("Orders DB")));
    endpoints.create(createCommand(tiny, system, "pe", endpoint("sql", "pe")));
    auto r = approval("pe", system);
    r.tenantId = tiny;
    endpoints.approve(r);
    endpoints.changeStatus(tiny, PrivateEndpointId("pe"), "ready", "", system);
    auto b = bindings.create(createCommand(tiny, system, "", binding("sql", "a")));
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { bindings.create(createCommand(tiny, system, "", binding("sql", "b"))); }));
    bindings.revoke(tiny, b.id, system);
    bindings.create(createCommand(tiny, system, "", binding("sql", "b")));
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
  r.roles = ["NetworkAdministrator"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(PrivateLinkErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "dana";
  login.password = "developer password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Bind", "Manage"], ok.scopes.to!string);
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
  assert(failsWith(PrivateLinkErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "developer password";
  pw.newPassword = "developer password";
  assert(failsWith(PrivateLinkErrorKind.invalid, () { c.ports.authentication.changePassword(pw); }) || failsWith(
      PrivateLinkErrorKind.ruleViolation, () { c.ports.authentication.changePassword(pw); }), "a new password");
  pw.newPassword = "a new developer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new developer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(PrivateLinkErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new developer password";
  assert(failsWith(PrivateLinkErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dana"), notes.map!(n => n.kind).array.to!string);
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("NetworkAdministrator"), Caller.system); }));
  // a custom role
  RoleInput qa;
  qa.name = "Quality";
  qa.scopes = ["Bind"];
  auto role = c.ports.roles.create(createCommand(t, admin, "Quality", qa));
  assert(role.scopes.canFind("Read") && role.scopes.canFind("Bind"), role.scopes.to!string);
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
  RequestContext net = viewer;
  net.userId = "nina";
  net.scopes = ["Read", "Bind", "Manage"];

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto body_ = Json(["id": Json("sql"), "name": Json("Orders DB"), "iaasProvider": Json("azure"),
      "resourceId": Json(azureSql), "region": Json("westeurope"), "labels": Json([Json("prod"), Json("sql")])]);
  assert(status(() { c.engine.create(viewer, "ServiceInstances", body_); }) == 403);
  auto row = c.engine.create(net, "ServiceInstances", body_);
  assert(row["status"].get!string == "pending" && row["labelsText"].get!string == "prod, sql" && row["endpoints"].get!long == 0,
    row.toString);
  auto x = c.engine.create(net, "ServiceInstances", Json(["name": Json("X"), "iaasProvider": Json("azure"),
      "resourceId": Json(azureSql), "region": Json("westeurope"), "status": Json("ready")]));
  assert(x["status"].get!string == "pending", "computed properties are dropped");
  c.engine.remove(net, "ServiceInstances", x["id"].get!string);
  assert(status(() { c.engine.create(net, "ServiceInstances", Json(["name": Json("Y"), "color": Json("red")])); }) == 400,
    "unknown properties");
  auto pe = c.engine.create(net, "PrivateEndpoints", Json(["serviceInstanceId": Json("sql"), "name": Json("pe-orders")]));
  assert(pe["nextStatuses"].get!string == "approved,rejected,failed" && pe["serviceInstanceName"].get!string == "Orders DB");
  assert(status(() { c.engine.invoke(viewer, "ApproveEndpoint", Json(["id": pe["id"]])); }) == 403);
  auto approved = c.engine.invoke(net, "ApproveEndpoint", Json(["id": pe["id"], "privateIpAddress": Json("10.1.0.4"),
      "hostname": Json("orders.privatelink.database.windows.net"), "port": Json(1433)]));
  assert(approved["status"].get!string == "approved" && approved["approvedAt"].type == Json.Type.string);
  assert(status(() { c.engine.invoke(net, "SetEndpointStatus", Json(["id": pe["id"], "status": Json("approved")])); }) == 422);
  c.engine.invoke(net, "SetEndpointStatus", Json(["id": pe["id"], "status": Json("ready")]));
  auto resolved = c.engine.invoke(viewer, "ResolveInstance", Json(["id": Json("sql")]));
  assert(resolved["privateIpAddress"].get!string == "10.1.0.4");
  auto b = c.engine.create(net, "ServiceBindings", Json(["serviceInstanceId": Json("sql"), "applicationId": Json("app-1")]));
  assert(parseJsonString(b["credentials"].get!string)["port"].get!long == 1433 && b["serviceInstanceName"].get!string == "Orders DB");
  auto sql = c.engine.read(viewer, "ServiceInstances", "sql");
  assert(sql["status"].get!string == "ready" && sql["activeBindings"].get!long == 1 && sql["port"].get!long == 1433, sql.toString);
  auto listed = c.engine.query(viewer, "PrivateEndpoints", ["$filter": "serviceInstanceId eq 'sql'"]);
  assert(listed.total == 1 && listed.rows[0]["activeBindings"].get!long == 1);
  c.engine.invoke(net, "SuspendInstance", Json(["id": Json("sql"), "reason": Json("maintenance")]));
  assert(c.engine.read(viewer, "ServiceInstances", "sql")["hostname"].type == Json.Type.null_);
  c.engine.invoke(net, "ResumeInstance", Json(["id": Json("sql")]));
  assert(c.engine.invoke(net, "RevokeBinding", Json(["id": b["id"]]))["status"].get!string == "revoked");
  assert(status(() { c.engine.query(net, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["instances"].get!long == 1 && stats["readyEndpoints"].get!long == 1 && stats["revokedBindings"].get!long == 1
      && stats["availabilityPercent"].get!long == 100, stats.toString);

  // German messages
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(net, "ServiceInstances", body_);
    assert(false);
  } catch (EntitySetException e) {
    assert(e.status == 409 && e.msg.canFind("existiert bereits"), e.msg);
  } catch (PrivateLinkException e) {
    assert(e.kind == PrivateLinkErrorKind.conflict && e.localized("de").length > 0);
  }
}

/// Notifications (broken and pending endpoints, suspended instances, changes of others) and the central search.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto net = as("nina", "Manage");
    instances.create(createCommand(t, net, "sql", instance("Orders DB")));
    endpoints.create(createCommand(t, net, "pe", endpoint("sql", "pe-orders")));
    assert(!notifications.list(t, as("nina", "Read"), "en").any!(n => n.kind == "change"), "not the own changes");
    auto notes = notifications.list(t, as("vic", "Read"), "de");
    assert(notes.any!(n => n.kind == "endpointPending"), notes.map!(n => n.kind).array.to!string);
    assert(notes.any!(n => n.kind == "change" && n.targetType == "endpoint" && n.targetId == "pe"), "changes of others");
    endpoints.reject(t, PrivateEndpointId("pe"), "no", net);
    notes = notifications.list(t, as("vic", "Read"), "en");
    assert(notes[0].kind == "endpointBroken" && notes[0].title == "Private endpoint 'pe-orders' is rejected", notes[0].title);
    assert(!notes.any!(n => n.kind == "endpointPending"));
    assert(notes.any!(n => n.title == "Private endpoint rejected: pe-orders (Orders DB)"), notes.map!(n => n.title).array.to!string);
    instances.suspend(t, ServiceInstanceId("sql"), "", net);
    assert(notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "instanceSuspended"));

    auto hits = search.search(t, "orders", 10, as("vic", "Read"));
    assert(hits.length >= 2 && hits[0].type == "instance", hits.map!(x => x.title).array.to!string);
    assert(hits.any!(x => x.type == "endpoint" && x.serviceInstanceId == "sql"));
    assert(search.search(t, "westeurope", 10, as("vic", "Read")).any!(x => x.type == "instance"));
    assert(!search.search(t, "admin", 10, as("vic", "Read")).any!(x => x.type == "role"));
    assert(search.search(t, "admin", 10, as("root", "Admin")).any!(x => x.type == "role"));
    assert(search.search(TenantId("other"), "orders", 10, as("vic", "Read")).length == 0, "the own tenant only");
  }
}

/// Demo content, the capabilities and the housekeeping of revoked bindings and the audit log.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"), clock.now);
  assert(r.instances == 4 && r.endpoints == 5 && r.bindings == 4, resultJson(r).toString);
  assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo"), clock.now); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.readyInstances == 2 && s.failedInstances == 1 && s.suspendedInstances == 1 && s.pendingEndpoints == 1
      && s.brokenEndpoints == 1 && s.activeBindings == 3 && s.revokedBindings == 1, s.to!string);
  assert(s.availabilityPercent == 66 && s.awsInstances == 1 && s.gcpInstances == 1, s.to!string);
  auto caps = capabilitiesJson("memory", "jwt", c.config.policy);
  assert(caps["builtInRoles"].length == 4, caps.toString);
  clock.advance(40 * 86_400);
  auto h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.bindings == 1 && h.logEntries > 0, resultJson(h).toString);
  assert(c.ports.bindings.list(t, system).length == 3);
}

private UploadFileRequest uploadOf(TenantId tenant, Caller caller, string name, string content, string folder = "") {
  UploadFileRequest r;
  r.tenantId = tenant;
  r.caller = caller;
  r.name = name;
  r.folder = folder;
  r.content = cast(const(ubyte)[]) content;
  return r;
}

/// File storage: upload, list by folder, download, rename / move, the rights
/// (Read / Bind for the own files / Manage), limits, the audit trail and
/// offboarding of a tenant.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  auto ada = as("ada", "Bind"), bob = as("bob", "Bind"), vic = as("vic", "Read"), net = as("net", "Manage");
  with (c.ports) {
    assert(failsWith(PrivateLinkErrorKind.forbidden, () { files.upload(uploadOf(t, vic, "a.txt", "x")); }), "Read cannot upload");
    assert(failsWith(PrivateLinkErrorKind.invalid, () { files.upload(uploadOf(t, ada, "a.txt", "")); }), "empty");
    assert(failsWith(PrivateLinkErrorKind.invalid, () { files.upload(uploadOf(t, ada, "a.txt", "x", "a/../b")); }), "folder");

    auto f = files.upload(uploadOf(t, ada, "C:\\Users\\ada\\report.pdf", "%PDF-1.7", " /reports//2026/ "));
    assert(f.name == "report.pdf" && f.folder == "reports/2026" && f.contentType == "application/pdf", f.to!string);
    assert(f.size == 8 && f.sha256.length == 64 && f.createdBy == UserId("ada"));
    files.upload(uploadOf(t, bob, "notes.txt", "hello", "misc"));

    assert(files.list(t, vic).length == 2 && files.list(t, vic, "reports").length == 1 && files.list(t, vic, "report").length == 0);
    auto d = files.download(t, f.id, vic);
    assert(d.content == cast(const(ubyte)[]) "%PDF-1.7" && d.file.id == f.id);
    auto u = files.usage(t, vic);
    assert(u.files == 2 && u.bytes == 13 && u.folders == ["misc", "reports/2026"], u.to!string);

    UpdateFileRequest rename;
    rename.tenantId = t;
    rename.caller = bob;
    rename.id = f.id.value;
    rename.name = "q2.pdf";
    assert(failsWith(PrivateLinkErrorKind.forbidden, () { files.update(rename); }), "only the owner or Manage");
    rename.caller = ada;
    rename.folder = "archive";
    auto renamed = files.update(rename);
    assert(renamed.name == "q2.pdf" && renamed.folder == "archive" && renamed.path == "archive/q2.pdf");
    rename.name = "bad/name";
    assert(failsWith(PrivateLinkErrorKind.invalid, () { files.update(rename); }));

    assert(failsWith(PrivateLinkErrorKind.forbidden, () { files.remove(t, f.id, bob); }));
    files.remove(t, f.id, net);
    assert(failsWith(PrivateLinkErrorKind.notFound, () { files.download(t, f.id, vic); }) && !c.fileContents.exists(t, f.id.value));
    assert(failsWith(PrivateLinkErrorKind.notFound, () { files.get(TenantId("other"), f.id, vic); }), "tenants are isolated");
    assert(auditLog.list(t).any!(e => e.eventType == "file.deleted") && auditLog.list(t).any!(e => e.eventType == "file.uploaded"));

    // offboarding removes metadata and contents
    TenantInput acmeInput;
    acmeInput.name = "ACME";
    acmeInput.adminPassword = "acme admin password";
    tenants.create(createCommand(TenantId("default"), as("root", "Admin"), "acme", acmeInput));
    auto acmeFile = files.upload(uploadOf(TenantId("acme"), ada, "x.bin", "1234"));
    tenants.remove(TenantId("default"), TenantEntryId("acme"), as("root", "Admin"));
    assert(files.list(TenantId("acme"), vic).length == 0 && !c.fileContents.exists(TenantId("acme"), acmeFile.id.value));
  }
}

/// File limits: per file and per tenant.
unittest {
  Json[string] o;
  o["storage"] = "memory";
  o["maxFileBytes"] = 10;
  o["maxTenantFileBytes"] = 15;
  auto c = new PrivateLinkContainer(loadPrivateLinkConfig(o, "/nonexistent"));
  c.audit.log = false;
  auto ada = as("ada", "Bind");
  with (c.ports) {
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { files.upload(uploadOf(t, ada, "big.bin", "0123456789X")); }));
    files.upload(uploadOf(t, ada, "a.bin", "0123456789"));
    assert(failsWith(PrivateLinkErrorKind.ruleViolation, () { files.upload(uploadOf(t, ada, "b.bin", "012345")); }), "tenant quota");
    files.upload(uploadOf(t, ada, "c.bin", "01234"));
    assert(files.usage(t, ada).percent == 100);
  }
}

/// File storage on the file system and through the file document store.
unittest {
  auto dir = buildPath(tempDir, "pl-flow-files-" ~ randomUUID.toString);
  scope (exit)
    () @trusted { if (exists(dir)) rmdirRecurse(dir); }();
  Json[string] o;
  o["storage"] = "file";
  o["dataFile"] = buildPath(dir, "data.json");
  o["fileDirectory"] = buildPath(dir, "files");
  auto c = new PrivateLinkContainer(loadPrivateLinkConfig(o, "/nonexistent"));
  c.audit.log = false;
  assert(c.fileContents.location == buildPath(dir, "files"));
  auto f = c.ports.files.upload(uploadOf(t, system, "a.txt", "persisted"));
  // a second container over the same files sees metadata and content
  auto again = new PrivateLinkContainer(loadPrivateLinkConfig(o, "/nonexistent"));
  again.audit.log = false;
  assert(again.ports.files.download(t, f.id, as("vic", "Read")).content == cast(const(ubyte)[]) "persisted");
}
