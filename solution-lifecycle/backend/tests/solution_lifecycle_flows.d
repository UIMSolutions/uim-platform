/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: archives (descriptors,
/// uniqueness, use), solutions (deploy, update, undeploy, failures, abort),
/// the worker, subscriptions between tenants, tenants (onboarding, plan
/// quotas, suspension, offboarding), the scopes (Read / Deploy / Manage /
/// Admin), the built-in login (users, roles, profile, password, locks), the
/// OData engine with scope enforcement, notifications, the central search,
/// demo content, housekeeping and every storage backend (MongoDB only with
/// SOLUTION_LIFECYCLE_TEST_MONGO_URI).
module backend.tests.solution_lifecycle_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.solution_lifecycle;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private SolutionLifecycleContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null,
  IDeploymentGateway gateway = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new SolutionLifecycleContainer(loadSolutionLifecycleConfig(o, "/nonexistent"), storage,
    clock !is null ? clock : new ManualClock(parseIsoTime("2026-06-01")), gateway);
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

private ArchiveInput archive(string mtaId, string version_, string namespace_ = "") {
  ArchiveInput i;
  i.namespace_ = namespace_;
  i.fileSizeBytes = 1024;
  i.targetPlatforms = ["CF"];
  i.descriptor = `{"ID": "` ~ mtaId ~ `", "version": "` ~ version_ ~ `", "modules": [
    {"name": "srv", "type": "nodejs", "provides": [{"name": "api"}], "requires": [{"name": "db"}]},
    {"name": "ui", "type": "html5", "requires": ["api"]}], "resources": [{"name": "db"}]}`;
  return i;
}

private DeployRequest deployment(TenantId tenant, string archiveId, string type = "standard", string space = "dev",
  string extension = "") {
  return DeployRequest(tenant, as("dana", "Deploy"), archiveId, type, space, extension);
}

/// Poll an operation to its end.
private MtaOperation toEnd(SolutionLifecycleContainer c, MtaOperation o) {
  foreach (_; 0 .. 20) {
    if (!o.isActive)
      return o;
    o = c.ports.operations.poll(o.tenantId, o.id, Caller.system);
  }
  assert(false, "the operation never ends");
}

private Mta solutionOf(SolutionLifecycleContainer c, MtaOperation o) {
  return c.ports.solutions.getSolution(o.tenantId, o.solutionId, Caller.system);
}

/// Register, deploy, update, abort, fail and undeploy — on any storage.
private void lifecycleFlow(SolutionLifecycleContainer c) {
  auto dana = as("dana", "Deploy");
  auto max = as("max", "Manage");
  with (c.ports) {
    auto a = archives.create(createCommand(t, dana, "shop-1", archive("shop", "1.0.0")));
    assert(a.validated && a.mtaId == "shop" && a.modules.length == 2 && a.requiredDependencies == ["db"]
        && a.fileName == "shop_1.0.0.mtar", a.to!string);
    archives.create(createCommand(t, dana, "shop-2", archive("shop", "1.1.0")));

    auto o = solutions.deploy(deployment(t, "shop-1"));
    assert(o.status == OperationStatus.queued && o.operationType == OperationType.deploy && o.createdBy.value == "dana");
    assert(solutionOf(c, o).status == MtaStatus.deploying && solutionOf(c, o).modules.length == 0, "nothing runs yet");
    assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { solutions.deploy(deployment(t, "shop-2")); }), "busy");
    assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { archives.remove(t, a.id, max); }), "in use");
    o = operations.poll(t, o.id, dana);
    assert(o.status == OperationStatus.running && o.progressPercent == 25 && o.logLines.length == 2);
    o = toEnd(c, o);
    assert(o.status == OperationStatus.finished && o.progressPercent == 100 && o.finishedAt > 0);
    auto m = solutionOf(c, o);
    assert(m.status == MtaStatus.deployed && m.mtaVersion == "1.0.0" && m.deployedAt > 0 && m.modules.length == 2);
    assert(m.modules[0].state == ModuleState.started && m.modules[0].urls.length == 1);
    assert(operations.poll(t, o.id, dana).status == OperationStatus.finished, "polling an ended operation changes nothing");
    assert(failsWith(SolutionLifecycleErrorKind.conflict, () { solutions.deploy(deployment(t, "shop-2")); }), "deployed: update it");
    auto other = toEnd(c, solutions.deploy(deployment(t, "shop-2", "standard", "prod")));
    assert(solutions.listSolutions(t, system).length == 2, "another space");

    // an update changes the version only when it finishes; aborting restores the state
    auto u = solutions.update(UpdateMtaRequest(t, dana, m.id.value, "shop-2", ""));
    assert(u.operationType == OperationType.update && u.previousVersion == "1.0.0" && u.mtaVersion == "1.1.0");
    assert(solutionOf(c, u).status == MtaStatus.updating && solutionOf(c, u).mtaVersion == "1.0.0");
    operations.poll(t, u.id, dana);
    u = operations.abort(t, u.id, dana);
    assert(u.status == OperationStatus.aborted && solutionOf(c, u).status == MtaStatus.deployed);
    assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { operations.abort(t, u.id, dana); }), "already ended");
    // a failing update keeps the running version
    auto f = toEnd(c, solutions.update(UpdateMtaRequest(t, dana, m.id.value, "shop-2", `{"simulateFailure": true}`)));
    assert(f.status == OperationStatus.failed && f.errorMessage.length);
    m = solutionOf(c, f);
    assert(m.status == MtaStatus.failed && m.mtaVersion == "1.0.0" && m.modules.length == 2 && m.statusMessage == f.errorMessage);
    u = toEnd(c, solutions.update(UpdateMtaRequest(t, dana, m.id.value, "shop-2", `{"extends": "shop"}`)));
    m = solutionOf(c, u);
    assert(m.status == MtaStatus.deployed && m.mtaVersion == "1.1.0" && m.archiveId.value == "shop-2" && m.statusMessage == "");
    archives.remove(t, a.id, max); // no longer used

    auto r = toEnd(c, solutions.undeploy(t, m.id, max));
    assert(r.status == OperationStatus.finished);
    assert(failsWith(SolutionLifecycleErrorKind.notFound, () { solutions.getSolution(t, m.id, system); }));
    toEnd(c, solutions.undeploy(t, other.solutionId, max));
    assert(solutions.listSolutions(t, system).length == 0 && operations.list(t, system).length == 7);
  }
}

unittest {
  auto c = newContainer();
  lifecycleFlow(c);
  foreach (e; ["archive.created", "archive.deleted", "solution.deployStarted", "solution.deployed", "solution.updateStarted",
      "solution.updated", "solution.undeployStarted", "solution.undeployed", "operation.failed", "operation.aborted"])
    assert(c.audit.types.canFind(e), e ~ " in " ~ c.audit.types.to!string);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-solution-lifecycle-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  lifecycleFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  auto sqlite = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  lifecycleFlow(sqlite);
  sqlite.ports.archives.create(createCommand(t, system, "kept", archive("kept", "1.0.0")));
  // a second process (CLI next to the server) sees the same data
  auto other = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  auto kept = other.ports.archives.get(t, MtaArchiveId("kept"), system);
  assert(kept.modules.length == 2 && kept.modules[1].requiredDependencies == ["api"]);

  auto mongoUri = () @trusted { return environment.get("SOLUTION_LIFECYCLE_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_solution_lifecycle_test_" ~ randomUUID.toString[0 .. 8];
    lifecycleFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Archives: validation, uniqueness, immutable content; deployments: first failures, retries, wrong input.
unittest {
  auto c = newContainer();
  auto dana = as("dana", "Deploy");
  with (c.ports) {
    archives.create(createCommand(t, dana, "a1", archive("shop", "1.0.0")));
    assert(failsWith(SolutionLifecycleErrorKind.conflict, () { archives.create(createCommand(t, dana, "a2", archive("shop", "1.0"))); }),
      "1.0 is 1.0.0");
    archives.create(createCommand(t, dana, "ns", archive("shop", "1.0.0", "blue")));
    auto wrong = archive("shop", "2.0.0");
    wrong.mtaVersion = "3.0.0";
    assert(failsWith(SolutionLifecycleErrorKind.invalid, () { archives.create(createCommand(t, dana, "w", wrong)); }));
    ArchiveInput plain;
    assert(failsWith(SolutionLifecycleErrorKind.invalid, () { archives.create(createCommand(t, dana, "p", plain)); }), "id is required");
    plain.mtaId = "legacy";
    plain.mtaVersion = "1.0.0";
    assert(!archives.create(createCommand(t, dana, "p", plain)).validated, "no descriptor");
    ArchiveInput edit;
    edit.description = "Shop";
    edit.mtaVersion = "9.0.0";
    assert(archives.update(updateCommand(t, dana, "a1", edit, "description")).description == "Shop");
    assert(failsWith(SolutionLifecycleErrorKind.invalid, () { archives.update(updateCommand(t, dana, "a1", edit, "mtaVersion")); }));

    assert(failsWith(SolutionLifecycleErrorKind.notFound, () { solutions.deploy(deployment(t, "nope")); }));
    assert(failsWith(SolutionLifecycleErrorKind.invalid, () { solutions.deploy(deployment(t, "a1", "galaxy")); }));
    assert(failsWith(SolutionLifecycleErrorKind.invalid, () { solutions.deploy(deployment(t, "a1", "standard", "a b")); }));
    assert(failsWith(SolutionLifecycleErrorKind.invalid, () {
        solutions.deploy(deployment(t, "a1", "standard", "dev", `{"extends": "other"}`));
      }));
    assert(solutions.listSolutions(t, system).length == 0 && operations.list(t, system).length == 0, "nothing was started");
    // a failed first deployment can be repeated on the same solution
    auto f = toEnd(c, solutions.deploy(deployment(t, "a1", "standard", "dev", `{"simulateFailure": true}`)));
    assert(solutionOf(c, f).status == MtaStatus.failed && !solutionOf(c, f).isRunning);
    auto ok = toEnd(c, solutions.deploy(deployment(t, "a1")));
    assert(ok.solutionId == f.solutionId && solutionOf(c, ok).status == MtaStatus.deployed);
    assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () {
        solutions.update(UpdateMtaRequest(t, dana, ok.solutionId.value, "p", ""));
      }), "another MTA");
    // an aborted first deployment leaves nothing running
    auto b = operations.abort(t, solutions.deploy(deployment(t, "ns")).id, dana);
    assert(solutionOf(c, b).status == MtaStatus.failed && solutionOf(c, b).statusMessage == "Aborted by dana");
  }
}

/// A deployer that throws fails the operation instead of the worker.
private class BrokenGateway : SimulatedDeploymentGateway {
  override DeploymentStep step(const MtaOperation operation, const MtaModule[] modules) {
    throw new Exception("connection refused");
  }
}

unittest {
  auto broken = newContainer(StorageSetup.init, null, new BrokenGateway);
  broken.ports.archives.create(createCommand(t, system, "a1", archive("shop", "1.0.0")));
  auto o = broken.ports.solutions.deploy(deployment(t, "a1"));
  auto worker = new OperationWorker(broken.ports, ["t"]);
  assert(worker.runOnce() == 1 && worker.runOnce() == 0);
  assert(broken.ports.operations.get(t, o.id, system).errorMessage == "connection refused");
  // the worker finishes operations without polling
  auto c = newContainer();
  c.ports.archives.create(createCommand(t, system, "a1", archive("shop", "1.0.0")));
  o = c.ports.solutions.deploy(deployment(t, "a1"));
  worker = new OperationWorker(c.ports, ["t"]);
  foreach (_; 0 .. 4)
    assert(worker.runOnce() == 1);
  assert(worker.runOnce() == 0 && solutionOf(c, o).status == MtaStatus.deployed);
}

/// Scopes: Read reads, Deploy deploys, Manage removes.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto viewer = as("vic", "Read");
    auto dana = as("dana", "Deploy");
    auto nobody = Caller.withScopes("x", []);
    assert(failsWith(SolutionLifecycleErrorKind.forbidden, () { archives.create(createCommand(t, viewer, "a", archive("shop", "1.0.0"))); }));
    archives.create(createCommand(t, dana, "a", archive("shop", "1.0.0")));
    auto request = deployment(t, "a");
    request.caller = viewer;
    assert(failsWith(SolutionLifecycleErrorKind.forbidden, () { solutions.deploy(request); }));
    auto o = solutions.deploy(deployment(t, "a"));
    assert(operations.get(t, o.id, viewer).isActive && solutions.listSolutions(t, viewer).length == 1);
    assert(failsWith(SolutionLifecycleErrorKind.forbidden, () { operations.poll(t, o.id, viewer); }));
    assert(failsWith(SolutionLifecycleErrorKind.forbidden, () { operations.abort(t, o.id, viewer); }));
    assert(failsWith(SolutionLifecycleErrorKind.forbidden, () { solutions.listSolutions(t, nobody); }));
    toEnd(c, o);
    assert(failsWith(SolutionLifecycleErrorKind.forbidden, () { solutions.undeploy(t, o.solutionId, dana); }));
    assert(failsWith(SolutionLifecycleErrorKind.forbidden, () { archives.remove(t, MtaArchiveId("a"), dana); }));
  }
}

private void onboard(SolutionLifecycleContainer c, string id, long maxSolutions = 0, long maxSubscriptions = 0) {
  TenantInput i;
  i.name = id;
  i.plan = "free";
  i.adminPassword = id ~ " admin password";
  i.maxSolutions = maxSolutions;
  i.maxSubscriptions = maxSubscriptions;
  c.ports.tenants.create(createCommand(TenantId("default"), as("root", "Admin"), id, i));
}

private void setTenantStatus(SolutionLifecycleContainer c, string id, string status) {
  TenantInput i;
  i.status = status;
  c.ports.tenants.update(updateCommand(TenantId("default"), as("root", "Admin"), id, i, "status"));
}

/// Subscriptions between tenants.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  onboard(c, "vendor");
  onboard(c, "buyer", 0, 1);
  auto vendor = TenantId("vendor"), buyer = TenantId("buyer");
  auto dana = as("dana", "Deploy");
  auto max = as("max", "Manage");
  with (c.ports) {
    archives.create(createCommand(vendor, system, "inv", archive("invoicing", "2.0.0")));
    archives.create(createCommand(vendor, system, "own", archive("internal", "1.0.0")));
    auto offered = toEnd(c, solutions.deploy(deployment(vendor, "inv", "provided")));
    toEnd(c, solutions.deploy(deployment(vendor, "own")));
    auto request = SubscribeRequest(buyer, dana, "vendor", "invoicing");
    assert(solutions.listProvided(buyer, dana).map!(m => m.mtaId).array == ["invoicing"], "standard solutions stay private");
    assert(solutions.listProvided(vendor, dana).length == 0, "not the own ones");
    assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { solutions.subscribe(SubscribeRequest(buyer, dana, "vendor", "internal")); }));
    assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { solutions.subscribe(SubscribeRequest(vendor, dana, "vendor", "invoicing")); }));

    auto o = solutions.subscribe(request);
    assert(o.operationType == OperationType.subscribe && solutions.countSubscribers(vendor, offered.solutionId) == 1);
    assert(failsWith(SolutionLifecycleErrorKind.conflict, () { solutions.subscribe(request); }));
    o = toEnd(c, o);
    auto s = solutions.getSubscription(buyer, o.subscriptionId, system);
    assert(s.status == SubscriptionStatus.subscribed && s.mtaVersion == "2.0.0" && s.subscribedAt > 0);
    assert(solutions.listSubscriptions(vendor, system).length == 0, "the provider does not get a record");
    // the provider cannot take it away
    assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { solutions.undeploy(vendor, offered.solutionId, max); }));
    assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () {
        tenants.remove(TenantId("default"), TenantEntryId("vendor"), as("root", "Admin"));
      }));
    // quota (one subscription)
    archives.create(createCommand(vendor, system, "crm", archive("crm", "1.0.0")));
    toEnd(c, solutions.deploy(deployment(vendor, "crm", "provided")));
    assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { solutions.subscribe(SubscribeRequest(buyer, dana, "vendor", "crm")); }));

    assert(failsWith(SolutionLifecycleErrorKind.forbidden, () { solutions.unsubscribe(buyer, s.id, dana); }));
    toEnd(c, solutions.unsubscribe(buyer, s.id, max));
    assert(solutions.listSubscriptions(buyer, system).length == 0);
    // a suspended provider offers nothing
    setTenantStatus(c, "vendor", "suspended");
    assert(solutions.listProvided(buyer, dana).length == 0);
    assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { solutions.subscribe(request); }));
    setTenantStatus(c, "vendor", "active");
    // aborting the first subscription leaves a failed one, which does not count and can be repeated
    auto aborted = operations.abort(buyer, solutions.subscribe(request).id, dana);
    assert(solutions.getSubscription(buyer, aborted.subscriptionId, system).status == SubscriptionStatus.failed);
    assert(solutions.countSubscribers(vendor, offered.solutionId) == 0);
    auto again = toEnd(c, solutions.subscribe(request));
    assert(again.subscriptionId == aborted.subscriptionId);
    // offboarding the subscriber frees the provider
    tenants.remove(TenantId("default"), TenantEntryId("buyer"), as("root", "Admin"));
    toEnd(c, solutions.undeploy(vendor, offered.solutionId, max));
    assert(c.audit.types.canFind("subscription.subscribed") && c.audit.types.canFind("subscription.unsubscribed"));
  }
}

/// Multi tenancy: onboarding, plan quotas, isolation, suspension and offboarding.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  auto provider = TenantId("default");
  auto admin = as("root", "Admin");
  with (c.ports) {
    onboard(c, "acme", 1);
    assert(failsWith(SolutionLifecycleErrorKind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(tenants.quotaOf(acme).solutions == 1 && tenants.quotaOf(acme).subscriptions == 5);
    archives.create(createCommand(acme, system, "a", archive("a", "1.0.0")));
    archives.create(createCommand(acme, system, "b", archive("b", "1.0.0")));
    auto o = toEnd(c, solutions.deploy(deployment(acme, "a")));
    assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { solutions.deploy(deployment(acme, "b")); }), "quota");
    assert(failsWith(SolutionLifecycleErrorKind.notFound, () { solutions.getSolution(t, o.solutionId, system); }), "tenants are isolated");
    assert(failsWith(SolutionLifecycleErrorKind.notFound, () { operations.get(t, o.id, system); }));
    archives.create(createCommand(t, system, "a", archive("a", "1.0.0")));
    assert(archives.list(t, system).length == 1, "the same id in another tenant");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).solutionQuota == 1);
    setTenantStatus(c, "acme", "suspended");
    assert(!tenants.isActive(acme) && statistics.compute(provider).suspendedTenants == 1);
    LoginRequest login;
    login.tenantId = acme;
    login.username = "admin";
    login.password = "acme admin password";
    assert(failsWith(SolutionLifecycleErrorKind.unauthorized, () { authentication.login(login); }) || failsWith(SolutionLifecycleErrorKind.forbidden,
        () { authentication.login(login); }), "suspended tenants cannot log in");
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(archives.list(acme, system).length == 0 && solutions.listSolutions(acme, system).length == 0
        && users.listUsers(acme).length == 0, "offboarded");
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
  r.roles = ["SolutionManager"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(SolutionLifecycleErrorKind.invalid, () { c.ports.users.createUser(r); }));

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
  assert(failsWith(SolutionLifecycleErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "developer password";
  pw.newPassword = "developer password";
  assert(failsWith(SolutionLifecycleErrorKind.invalid, () { c.ports.authentication.changePassword(pw); }) || failsWith(
      SolutionLifecycleErrorKind.ruleViolation, () { c.ports.authentication.changePassword(pw); }), "a new password");
  pw.newPassword = "a new developer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new developer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(SolutionLifecycleErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new developer password";
  assert(failsWith(SolutionLifecycleErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dana"), notes.map!(n => n.kind).array.to!string);
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("SolutionManager"), Caller.system); }));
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
  RequestContext dana = viewer;
  dana.userId = "dana";
  dana.scopes = ["Read", "Deploy"];
  RequestContext max = viewer;
  max.userId = "max";
  max.scopes = ["Read", "Deploy", "Manage"];

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto body_ = Json(["id": Json("a1"), "namespace": Json("blue"), "descriptor": Json(archive("shop", "1.0.0").descriptor),
      "targetPlatforms": Json([Json("CF"), Json("KYMA")]), "fileSizeBytes": Json(5_000_000_000L)]);
  assert(status(() { c.engine.create(viewer, "MtaArchives", body_); }) == 403);
  auto row = c.engine.create(dana, "MtaArchives", body_);
  assert(row["mtaId"].get!string == "shop" && row["targetPlatformsText"].get!string == "CF, KYMA"
      && row["moduleCount"].get!long == 2 && row["fileSizeBytes"].get!long == 5_000_000_000L
      && row["namespace"].get!string == "blue" && row["validated"].get!bool, row.toString);
  assert(status(() { c.engine.create(dana, "MtaArchives", Json(["mtaId": Json("x"), "color": Json("red")])); }) == 400,
    "unknown properties");
  assert(status(() { c.engine.create(dana, "Mtas", Json(["mtaId": Json("x")])); }) == 405, "solutions change by actions");
  assert(status(() { c.engine.invoke(viewer, "DeployMta", Json(["archiveId": Json("a1")])); }) == 403);
  auto o = c.engine.invoke(dana, "DeployMta", Json(["archiveId": Json("a1"), "spaceId": Json("dev"),
      "solutionType": Json("provided")]));
  assert(o["status"].get!string == "queued" && o["active"].get!bool && o["createdBy"].get!string == "dana", o.toString);
  auto id = o["id"].get!string, solution = o["solutionId"].get!string;
  assert(c.engine.read(viewer, "Mtas", solution)["busy"].get!bool);
  foreach (_; 0 .. 4)
    o = c.engine.invoke(dana, "PollOperation", Json(["id": Json(id)]));
  assert(o["status"].get!string == "finished" && o["logText"].get!string.canFind("Finished") && !o["active"].get!bool);
  c.engine.create(dana, "MtaArchives", Json(["id": Json("a2"), "namespace": Json("blue"),
      "descriptor": Json(archive("shop", "1.2.0").descriptor)]));
  auto s = c.engine.read(viewer, "Mtas", solution);
  assert(s["status"].get!string == "deployed" && s["updateVersion"].get!string == "1.2.0"
      && s["updateArchiveId"].get!string == "a2" && parseJsonString(s["modules"].get!string).length == 2, s.toString);
  assert(status(() { c.engine.invoke(dana, "UndeployMta", Json(["id": Json(solution)])); }) == 403);
  assert(status(() { c.engine.invoke(dana, "AbortOperation", Json(["id": Json(id)])); }) == 422);
  assert(c.engine.query(viewer, "MtaOperations", ["$filter": "solutionId eq '" ~ solution ~ "' and status eq 'finished'"]).total == 1);
  assert(c.engine.read(viewer, "MtaArchives", "a1")["solutions"].get!long == 1);
  assert(c.engine.invoke(max, "UndeployMta", Json(["id": Json(solution)]))["operationType"].get!string == "undeploy");
  assert(status(() { c.engine.query(max, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["archives"].get!long == 2 && stats["solutions"].get!long == 1 && stats["busySolutions"].get!long == 1
      && stats["runningOperations"].get!long == 1 && stats["successPercent"].get!long == 100, stats.toString);

  // another tenant sees the offer without internals (nothing while it is being undeployed)
  RequestContext buyer = dana;
  buyer.tenantId = "default";
  assert(c.engine.query(buyer, "ProvidedSolutions", null).total == 0);

  // German messages
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(max, "MtaArchives", body_);
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 409 && e.msg.canFind("existiert bereits"), e.msg);
}

/// Notifications (failures, own operations, updates, changes of others) and the central search.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto dana = as("dana", "Deploy");
  auto vic = as("vic", "Read");
  with (c.ports) {
    archives.create(createCommand(t, dana, "a1", archive("shop", "1.0.0")));
    auto o = solutions.deploy(deployment(t, "a1"));
    assert(notifications.list(t, dana, "en").any!(n => n.kind == "operationRunning" && n.targetId == o.id.value));
    assert(!notifications.list(t, dana, "en").any!(n => n.kind == "change"), "not the own changes");
    toEnd(c, o);
    auto notes = notifications.list(t, vic, "de");
    assert(notes.any!(n => n.title == "Lösung deployt: shop 1.0.0" && n.targetType == "solution"
        && n.targetId == o.solutionId.value), notes.map!(n => n.title).array.to!string);
    assert(!notes.any!(n => n.kind == "operationFinished") && notifications.list(t, dana, "en").any!(n => n.kind == "operationFinished"));
    archives.create(createCommand(t, dana, "a2", archive("shop", "1.1.0")));
    assert(notifications.list(t, dana, "en").any!(n => n.kind == "updateAvailable" && n.title == "Update for 'shop (dev)' available"));
    assert(!notifications.list(t, vic, "en").any!(n => n.kind == "updateAvailable"), "only who can update");
    toEnd(c, solutions.update(UpdateMtaRequest(t, dana, o.solutionId.value, "a2", `{"simulateFailure": true}`)));
    notes = notifications.list(t, vic, "en");
    assert(notes[0].kind == "operationFailed" && notes[0].title == "Update of 'shop' failed", notes[0].title);
    toEnd(c, solutions.update(UpdateMtaRequest(t, dana, o.solutionId.value, "a2", "")));
    assert(!notifications.list(t, vic, "en").any!(n => n.kind == "operationFailed"), "repaired");

    auto hits = search.search(t, "shop", 20, vic);
    assert(hits[0].type == "solution" && hits.any!(h => h.type == "archive") && hits.any!(h => h.type == "operation"),
      hits.map!(h => h.type).array.to!string);
    assert(search.search(t, "SHOP 1.1", 20, vic)[0].id == "a2");
    c.bootstrapTenant("t");
    assert(!search.search(t, "viewer", 20, vic).any!(h => h.type == "role"));
    assert(search.search(t, "viewer", 20, as("root", "Admin")).any!(h => h.type == "role"));
    assert(search.search(TenantId("other"), "shop", 20, vic).length == 0, "tenants are isolated");
  }
}

/// Demo content, the capabilities and the housekeeping (retention).
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto seeded = seedDemoData(c.ports, t, UserId("max"));
  assert(seeded == SeedResult(5, 4, 5), seeded.to!string);
  assert(failsWith(SolutionLifecycleErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("max")); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.archives == 5 && s.solutions == 4 && s.deployedSolutions == 2 && s.failedSolutions == 1 && s.busySolutions == 1
      && s.providedSolutions == 1 && s.updatesAvailable == 1 && s.runningOperations == 1 && s.successPercent == 75, s.to!string);
  foreach (_; 0 .. 4)
    c.ports.operations.advanceAll(t);
  assert(c.ports.statistics.compute(t).deployedSolutions == 3);
  assert(c.ports.housekeeping.run(t, UserId("system")).total == 0);
  clock.advance(91 * 86_400);
  auto r = c.ports.housekeeping.run(t, UserId("system"));
  // only the first deployment of the shop is not the last operation of a solution
  assert(r.operations == 1 && r.logEntries > 0 && c.ports.operations.list(t, system).length == 4, r.to!string);
}

/// The command line starts: no command clashes with the generic ones of the framework.
unittest {
  auto app = buildSolutionLifecycleCli(newContainer(), (string text) {});
  foreach (name; ["archives", "deploy", "upgrade", "undeploy", "subscribe", "poll"])
    assert(app.registered.any!(c => c.path == [name]), name);
}
