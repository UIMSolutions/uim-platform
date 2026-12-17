/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: the built-in catalogs,
/// custom catalogs and commands (validation, copies, references, export /
/// import), input sets with masked secrets, executions (http, conditions,
/// nested commands, approvals with four eyes, cancel, retry, timeouts),
/// schedules and triggers run by the housekeeping and by events, service
/// accounts with client credentials, the tenant registry with quotas, the
/// built-in login, the OData engine with scope enforcement, German
/// messages, notifications, the central search, demo content and every
/// storage backend (MongoDB only with AUTOMATION_PILOT_TEST_MONGO_URI).
module automation_pilot_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.automation_pilot;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private AplContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new AplContainer(loadAplConfig(o, "/nonexistent"), storage,
    clock !is null ? clock : new ManualClock(nowStdTime()));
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

private Execution run(AplContainer c, Caller who, string command, string[] input, string inputSet = "") {
  ExecuteCommand x;
  x.tenantId = t;
  x.caller = who;
  x.commandId = command;
  x.input = input;
  x.inputSetId = inputSet;
  return c.ports.executions.execute(x);
}

/// A custom catalog with a command that restarts after an approval.
private void setUpContent(AplContainer c, Caller who) {
  with (c.ports) {
    catalogs.create(createCommand(t, who, "ops", CatalogInput("Operations", "", "1.0.0", ["team"])));
    commands.create(createCommand(t, who, "restart", CommandInput("ops", "Restart with approval", "", "1.0.0",
        `[{"key":"app","required":true},{"key":"token","type":"secret","required":true}]`,
        `[{"name":"approve","kind":"approval","config":{"message":"restart $(.execution.input.app)?"}},
          {"name":"restart","kind":"command","config":{"command":"cf-restart-app","input.app":"$(.execution.input.app)",
           "input.token":"$(.execution.input.token)"}}]`,
        `[{"key":"status","value":"$(.steps.restart.output.status)"}]`, 3600, [], false)));
  }
}

/// Content → executions → approvals → retry, on any storage.
private void executionFlow(AplContainer c, ManualClock clock) {
  setUpContent(c, system);
  auto ann = as("ann", "Execute");
  auto bob = as("bob", "Execute");
  with (c.ports) {
    // a built-in command succeeds; outputs are evaluated
    auto e = run(c, ann, "echo", ["text=hi there"]);
    assert(e.status == ExecutionStatus.succeeded && e.outputs == ["text=hi there"], e.message);
    assert(e.runs[0].status == StepStatus.succeeded && e.createdBy == UserId("ann"));
    // http steps against the simulated gateway, with retries
    e = run(c, ann, "health-check", ["url=https://shop.example.com/health"]);
    assert(e.status == ExecutionStatus.succeeded && e.outputs == ["status=200"], e.message);
    e = run(c, ann, "health-check", ["url=https://legacy.example.com/unhealthy"]);
    assert(e.status == ExecutionStatus.failed && e.runs[0].attempts == 3 && e.message.canFind("503"), e.message);
    // an approval: not by the starter, then the nested command runs
    e = run(c, ann, "restart", ["app=shop", "token=s3cret"]);
    assert(e.isWaiting && e.waitingStep == "approve" && e.message == "restart shop?", e.message);
    assert(e.input.canFind("token=" ~ maskedValue) && !e.input.canFind("token=s3cret"));
    assert(failsWith(AplErrorKind.forbidden, () { executions.decide(t, e.id, "approve", "", ann); }), "four eyes");
    clock.advance(60);
    e = executions.decide(t, e.id, "approve", "go", bob);
    assert(e.status == ExecutionStatus.succeeded && e.outputs == ["status=200"], e.message);
    assert(e.runs[0].decidedBy == "bob" && e.runtimeInput.length == 0, "secrets are dropped when finished");
    assert(executions.get(t, e.id, system).runtimeInput.length == 0);
    // rejection and retry: the secret is not kept → retry refused without an input set
    e = run(c, ann, "restart", ["app=shop", "token=s3cret"]);
    e = executions.decide(t, e.id, "reject", "not now", bob);
    assert(e.status == ExecutionStatus.failed && e.message.canFind("rejected by bob"));
    assert(failsWith(AplErrorKind.ruleViolation, () { executions.retry(t, e.id, ann); }));
    inputSets.create(createCommand(t, system, "shop", InputSetInput("Shop", "", "restart", ["app=shop",
        "token=s3cret"], [])));
    auto withSet = run(c, ann, "restart", null, "shop");
    assert(withSet.isWaiting && withSet.inputSetId == "shop");
    withSet = executions.cancel(t, withSet.id, "wrong window", bob);
    assert(withSet.status == ExecutionStatus.cancelled && withSet.runs[0].status == StepStatus.skipped);
    auto retried = executions.retry(t, withSet.id, ann);
    assert(retried.isWaiting && retried.retryOf == withSet.id.value && retried.trigger == ExecutionTrigger.retry);
    assert(failsWith(AplErrorKind.ruleViolation, () { executions.retry(t, retried.id, ann); }), "still waiting");
    // timeouts by the housekeeping
    clock.advance(3601);
    auto hk = housekeeping.run(t, UserId("system"));
    assert(hk.timedOutExecutions == 1, resultJson(hk).toString);
    assert(executions.get(t, retried.id, system).status == ExecutionStatus.timedOut);
    // finished executions can be deleted (Configure), unfinished ones not
    auto w = run(c, ann, "restart", null, "shop");
    assert(failsWith(AplErrorKind.ruleViolation, () { executions.remove(t, w.id, system); }));
    assert(failsWith(AplErrorKind.forbidden, () { executions.remove(t, retried.id, ann); }));
    executions.remove(t, retried.id, system);
    assert(failsWith(AplErrorKind.notFound, () { executions.get(t, retried.id, system); }));
  }
}

unittest {
  auto clock = new ManualClock(nowStdTime());
  executionFlow(newContainer(StorageSetup.init, clock), clock);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-apl-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  auto clock = new ManualClock(nowStdTime());
  executionFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json"))), clock), clock);
  clock = new ManualClock(nowStdTime());
  executionFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))), clock), clock);
  // a second process (CLI next to the server) sees the data
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  assert(other.ports.commands.get(t, CommandId("restart"), system).definition.hasApproval);
  assert(other.ports.inputSets.get(t, InputSetId("shop"), system).maskedValues == ["app=shop", "token=" ~ maskedValue]);
  assert(other.ports.executions.list(t, system).length == 7);

  auto mongoUri = () @trusted { return environment.get("AUTOMATION_PILOT_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_automation_pilot_test_" ~ randomUUID.toString[0 .. 8];
    clock = new ManualClock(nowStdTime());
    executionFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db)), clock), clock);
  }
}

/// Content rules: built-in content is read only, copies, references, unique names, export / import.
unittest {
  auto c = newContainer();
  auto dev = as("dev", "Design");
  with (c.ports) {
    assert(catalogs.list(t, system).length == 2 && commands.list(t, system).length == 8, "bootstrap loads the catalog");
    assert(catalogs.loadBuiltIn(t, system) == 0, "idempotent");
    assert(failsWith(AplErrorKind.forbidden, () { catalogs.loadBuiltIn(t, dev); }), "Configure");
    assert(failsWith(AplErrorKind.ruleViolation, () {
        commands.update(updateCommand(t, dev, "echo", CommandInput("", "Echo 2"), "name"));
      }));
    assert(failsWith(AplErrorKind.ruleViolation, () { commands.remove(t, CommandId("echo"), dev); }));
    assert(failsWith(AplErrorKind.ruleViolation, () { catalogs.remove(t, CatalogId("sap-utilities"), dev); }));
    // a copy into the own catalog (the only custom one is the default target)
    catalogs.create(createCommand(t, dev, "mine", CatalogInput("Mine")));
    auto copy = commands.copy(t, CommandId("health-check"), "", "", dev);
    assert(copy.catalogId == "mine" && copy.name == "HTTP health check (copy)" && !copy.builtIn);
    auto copy2 = commands.copy(t, CommandId("health-check"), "hc2", "mine", dev);
    assert(copy2.name == "HTTP health check (copy 2)");
    commands.update(updateCommand(t, dev, "hc2", CommandInput("", "", "", "", "", "", "", 30), "timeoutSeconds"));
    // invalid definitions and references
    auto bad = CommandInput("mine", "Bad", "", "1.0.0", "[]", `[{"name":"a","kind":"command","config":{"command":"ghost"}}]`);
    assert(failsWith(AplErrorKind.notFound, () { commands.create(createCommand(t, dev, "bad", bad)); }));
    bad.steps = `[{"name":"a","kind":"echo","config":{"x":"$(.execution.input.nope)"}}]`;
    assert(failsWith(AplErrorKind.invalid, () { commands.create(createCommand(t, dev, "bad", bad)); }));
    bad.steps = `[{"name":"a","kind":"echo"}]`;
    bad.name = "hc2";
    commands.create(createCommand(t, dev, "ok", bad));
    bad.name = "OK";
    assert(failsWith(AplErrorKind.conflict, () { commands.create(createCommand(t, dev, "ok", bad)); }));
    bad.name = "HC2";
    assert(failsWith(AplErrorKind.conflict, () { commands.create(createCommand(t, dev, "ok2", bad)); }), "unique names");
    // a command used by another one or by an input set cannot be deleted
    bad.name = "Caller";
    bad.steps = `[{"name":"a","kind":"command","config":{"command":"ok"}}]`;
    commands.create(createCommand(t, dev, "caller", bad));
    assert(failsWith(AplErrorKind.ruleViolation, () { commands.remove(t, CommandId("ok"), dev); }));
    inputSets.create(createCommand(t, dev, "hc-in", InputSetInput("HC", "", "hc2", ["url=https://x.example.com"], [])));
    assert(failsWith(AplErrorKind.ruleViolation, () { commands.remove(t, CommandId("hc2"), dev); }));
    assert(failsWith(AplErrorKind.invalid, () {
        inputSets.create(createCommand(t, dev, "x", InputSetInput("X", "", "hc2", ["nope=1"], [])));
      }), "undeclared input");
    assert(failsWith(AplErrorKind.ruleViolation, () { catalogs.remove(t, CatalogId("mine"), dev); }));
    // export → import into another tenant
    auto doc = catalogs.exportCatalog(t, CatalogId("mine"), dev);
    assert(doc["format"].get!string == contentFormat && doc["commands"].length == 4, doc.toString);
    auto u = TenantId("u");
    c.bootstrapTenant("u");
    auto imported = catalogs.importCatalog(u, doc, dev);
    assert(imported.name == "Mine" && commands.list(u, system).count!(x => x.catalogId == "mine") == 4);
    auto again = catalogs.importCatalog(u, doc, dev);
    assert(commands.list(u, system).length == 12, "replace, not duplicate");
    assert(failsWith(AplErrorKind.invalid, () { catalogs.importCatalog(u, Json(["format": Json("x")]), dev); }));
    assert(failsWith(AplErrorKind.ruleViolation, () { catalogs.importCatalog(u, catalogs.exportCatalog(t,
        CatalogId("sap-utilities"), dev), dev); }), "built-in catalogs are not imported");
  }
}

/// Schedules run by the housekeeping; triggers run by events.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-12-10T05:00:00Z"));
  auto c = newContainer(StorageSetup.init, clock);
  auto ops = as("ops", "Design");
  with (c.ports) {
    inputSets.create(createCommand(t, ops, "shop", InputSetInput("Shop health", "", "health-check",
        ["url=https://shop.example.com/health"], [])));
    auto s = schedules.create(createCommand(t, ops, "morning", ScheduleInput("Morning check", "", "health-check", "shop",
        null, "recurring", "0 6 * * *", "")));
    assert(isoTimeText(s.nextRunAt) == "2026-12-10T06:00:00Z");
    auto once = schedules.create(createCommand(t, ops, "once", ScheduleInput("Once", "", "echo", "", ["text=once"],
        "once", "", "2026-12-10T05:30:00Z")));
    assert(once.nextRunAt == parseIsoTime("2026-12-10T05:30:00Z"));
    assert(failsWith(AplErrorKind.invalid, () {
        schedules.create(createCommand(t, ops, "bad", ScheduleInput("Bad", "", "echo", "", null, "recurring", "99 * * * *")));
      }));
    assert(failsWith(AplErrorKind.ruleViolation, () {
        schedules.create(createCommand(t, ops, "bad", ScheduleInput("Bad", "", "echo", "shop", null)));
      }), "the input set belongs to another command");
    clock.advance(31 * 60);
    auto r = housekeeping.run(t, UserId("system"));
    assert(r.scheduledRuns == 1, resultJson(r).toString);
    once = schedules.get(t, ScheduleId("once"), system);
    assert(once.status == ScheduleStatus.completed && once.runs == 1 && once.lastStatus == "succeeded");
    clock.advance(30 * 60);
    r = housekeeping.run(t, UserId("system"));
    s = schedules.get(t, ScheduleId("morning"), system);
    assert(r.scheduledRuns == 1 && s.runs == 1 && isoTimeText(s.nextRunAt) == "2026-12-11T06:00:00Z");
    auto e = executions.get(t, ExecutionId(s.lastExecutionId), system);
    assert(e.trigger == ExecutionTrigger.schedule && e.scheduleId == "morning" && e.status == ExecutionStatus.succeeded);
    // pause and resume (Execute)
    assert(failsWith(AplErrorKind.forbidden, () { schedules.pause(t, s.id, as("v", "Read")); }));
    schedules.pause(t, s.id, as("x", "Execute"));
    clock.advance(86_400);
    assert(housekeeping.run(t, UserId("system")).scheduledRuns == 0, "paused");
    s = schedules.resume(t, s.id, as("x", "Execute"));
    assert(s.isActive && s.nextRunAt > clock.now, "missed runs are skipped");
    // triggers
    triggers.create(createCommand(t, ops, "cpu", TriggerInput("CPU", "", "alert.cpu*", "", "$(.event.data.severity) == CRITICAL",
        "echo", "", ["text=restart $(.event.data.app)"], true)));
    triggers.create(createCommand(t, ops, "off", TriggerInput("Off", "", "alert.*", "", "", "echo", "", ["text=x"], false)));
    assert(failsWith(AplErrorKind.invalid, () {
        triggers.create(createCommand(t, ops, "bad", TriggerInput("Bad", "", "alert.*", "", "", "echo", "", ["nope=x"], true)));
      }));
    auto started = executions.publish(t, AutomationEvent("alert.cpu.high", "monitor", ["severity": "CRITICAL",
        "app": "shop"]), as("monitor", "Execute"));
    assert(started.length == 1 && started[0].outputs == ["text=restart shop"] && started[0].trigger == ExecutionTrigger.event);
    assert(executions.publish(t, AutomationEvent("alert.cpu.high", "", ["severity": "LOW"]), system).length == 0);
    assert(triggers.get(t, TriggerId("cpu"), system).fired == 1);
    assert(failsWith(AplErrorKind.forbidden, () { executions.publish(t, AutomationEvent("x"), as("v", "Read")); }));
  }
}

/// Service accounts: secrets shown once, client credentials, revocation and expiry.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  auto cfg = as("cfg", "Configure");
  with (c.ports) {
    assert(failsWith(AplErrorKind.forbidden, () {
        accounts.create(createCommand(t, as("d", "Design"), "ci", AccountInput("CI", "", ["Execute"])));
      }));
    assert(failsWith(AplErrorKind.invalid, () {
        accounts.create(createCommand(t, cfg, "ci", AccountInput("CI", "", ["Admin"])));
      }), "never Admin");
    auto a = accounts.create(createCommand(t, cfg, "ci", AccountInput("CI", "", ["Execute"])));
    assert(a.scopes == ["Read", "Execute"] && !a.isUsableAt(clock.now), "no secret yet");
    auto s1 = accounts.rotateSecret(t, a.id, cfg);
    assert(s1.length >= 40 && accounts.get(t, a.id, system).secretHint == s1[$ - 4 .. $]);
    assert(failsWith(AplErrorKind.unauthorized, () { accounts.authenticate(t, "ci", "wrong"); }));
    auto token = accounts.authenticate(t, "ci", s1);
    auto ctx = resolveRequestContext("Bearer " ~ token.accessToken, "", "", "default", c.security.verifier);
    assert(ctx.authenticated && ctx.userId == "ci" && ctx.hasScope("Execute") && !ctx.hasScope("Design"));
    auto s2 = accounts.rotateSecret(t, a.id, cfg);
    assert(failsWith(AplErrorKind.unauthorized, () { accounts.authenticate(t, "ci", s1); }), "the old secret stops working");
    accounts.update(updateCommand(t, cfg, "ci", AccountInput("", "", null, "revoked"), "status"));
    assert(failsWith(AplErrorKind.unauthorized, () { accounts.authenticate(t, "ci", s2); }));
    accounts.update(updateCommand(t, cfg, "ci", AccountInput("", "", null, "active", isoDateText(plusDays(clock.now, 3))),
        "status", "expiresAt"));
    accounts.authenticate(t, "ci", s2);
    auto notes = notifications.list(t, cfg, "en");
    assert(notes.any!(n => n.kind == "expiringAccount" && n.targetId == "ci"), notes.map!(n => n.kind).array.to!string);
    clock.advance(4 * 86_400);
    assert(failsWith(AplErrorKind.unauthorized, () { accounts.authenticate(t, "ci", s2); }), "expired");
    assert(c.audit.types.canFind("secret.generated") && c.audit.types.canFind("token.issued"));
  }
}

/// Multi tenancy: onboarding, isolation, quotas of the plan, suspension, offboarding.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  auto provider = TenantId("default");
  auto admin = as("root", "Admin", "Configure");
  with (c.ports) {
    assert(failsWith(AplErrorKind.forbidden, () {
        tenants.create(createCommand(t, admin, "acme", TenantInput("ACME", "", "free", "active", "boss", "boss password 1")));
      }), "provider tenant only");
    tenants.create(createCommand(provider, admin, "acme", TenantInput("ACME", "", "free", "active", "boss",
        "boss password 1", "", 0, 3, 0)));
    auto acme = TenantId("acme");
    c.bootstrapTenant("acme");
    LoginRequest login;
    login.tenantId = acme;
    login.username = "boss";
    login.password = "boss password 1";
    assert(authentication.login(login).scopes.canFind("Admin"));
    assert(tenants.quotaOf(acme).commands == 10 && tenants.quotaOf(acme).executionsPerDay == 3);
    // isolation
    catalogs.create(createCommand(acme, admin, "acme-ops", CatalogInput("ACME Ops")));
    assert(catalogs.list(t, system).all!(x => x.id.value != "acme-ops"));
    // quotas: executions per day and own commands
    foreach (_; 0 .. 4)
      run(c, as("boss", "Execute"), "echo", ["text=x"]); // tenant t is not registered: unlimited
    ExecuteCommand x;
    x.tenantId = acme;
    x.caller = system;
    x.commandId = "echo";
    x.input = ["text=1"];
    foreach (_; 0 .. 3)
      executions.execute(x);
    assert(failsWith(AplErrorKind.ruleViolation, () { executions.execute(x); }), "3 per day");
    foreach (i; 0 .. 10)
      commands.create(createCommand(acme, system, "c" ~ i.to!string, CommandInput("acme-ops", "C" ~ i.to!string, "", "1.0.0",
          "[]", `[{"name":"a","kind":"echo"}]`)));
    assert(failsWith(AplErrorKind.ruleViolation, () {
        commands.create(createCommand(acme, system, "c10", CommandInput("acme-ops", "C10", "", "1.0.0", "[]",
          `[{"name":"a","kind":"echo"}]`)));
      }), "built-in commands do not count, own ones do");
    auto stats = statistics.compute(acme);
    assert(stats.commandQuota == 10 && stats.customCommands == 10 && stats.executionsLast24h == 3);
    assert(notifications.list(acme, as("boss", "Admin"), "en").any!(n => n.kind == "quota"));
    // suspension and offboarding
    tenants.update(updateCommand(provider, admin, "acme", TenantInput("", "", "", "suspended"), "status"));
    assert(!tenants.isActive(acme));
    assert(failsWith(AplErrorKind.unauthorized, () { authentication.login(login); }));
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(commands.list(acme, system).length == 0 && users.listUsers(acme).length == 0);
  }
}

/// The built-in login: users, roles, tokens, locks and the last administrator.
unittest {
  auto c = newContainer();
  assert(c.ports.users.ensureAdministrator(t, "admin", "admin password 1"));
  assert(!c.ports.users.ensureAdministrator(t, "admin2", "admin password 2"), "only once");
  CreateUserRequest r;
  r.tenantId = t;
  r.actor = UserId("admin");
  r.id = "dev";
  r.password = "developer password";
  r.roles = ["Developer"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(AplErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "dev";
  login.password = "developer password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Execute", "Design"], ok.scopes.to!string);
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "dev" && ctx.hasScope("Design"));

  UpdateProfileRequest profile;
  profile.tenantId = t;
  profile.actor = UserId("dev");
  profile.language = "de";
  profile.displayName = "Dana Developer";
  auto me = c.ports.authentication.updateProfile(profile);
  assert(me.language == "de" && me.displayName == "Dana Developer");
  ChangePasswordRequest pw;
  pw.tenantId = t;
  pw.actor = UserId("dev");
  pw.currentPassword = "wrong";
  pw.newPassword = "a new developer password";
  assert(failsWith(AplErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "developer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new developer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(AplErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new developer password";
  assert(failsWith(AplErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dev"), notes.map!(n => n.kind).array.to!string);
  assert(notes.any!(n => n.kind == "failedLogins"));
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dev"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(AplErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dev");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(AplErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(AplErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Operator"), Caller.system); }));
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

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto catalog = parseJsonString(`{"id":"ops","name":"Ops","labels":["team"]}`);
  assert(status(() { c.engine.create(viewer, "Catalogs", catalog); }) == 403);
  RequestContext dev = viewer;
  dev.userId = "dev";
  dev.scopes = ["Read", "Execute", "Design"];
  assert(c.engine.create(dev, "Catalogs", catalog)["labelsText"].get!string == "team");
  auto cmd = c.engine.create(dev, "Commands", parseJsonString(`{"id":"hello","catalogId":"ops","name":"Hello",
    "parameters":[{"key":"who","required":true}],
    "steps":[{"name":"ok","kind":"approval"},{"name":"say","kind":"echo","config":{"text":"hi $(.execution.input.who)"}}],
    "outputs":[{"key":"text","value":"$(.steps.say.output.text)"}]}`));
  assert(cmd["stepsText"].get!string == "ok → say" && cmd["hasApproval"].get!bool && cmd["parametersText"].get!string == "who*",
    cmd.toString);
  assert(status(() { c.engine.update(dev, "Commands", "echo", Json(["name": Json("x")])); }) == 422, "built-in");
  assert(status(() { c.engine.invoke(viewer, "ExecuteCommand", Json(["commandId": Json("hello"),
      "input": Json("who=ann")])); }) == 403);
  auto x = c.engine.invoke(dev, "ExecuteCommand", Json(["commandId": Json("hello"), "input": Json("who=ann")]));
  assert(x["status"].get!string == "waiting" && x["waitingStep"].get!string == "ok" && x["startedBy"].get!string == "dev");
  assert(status(() { c.engine.invoke(dev, "DecideExecution", Json(["id": x["id"], "decision": Json("approve")])); }) == 403);
  RequestContext op = viewer;
  op.userId = "op";
  op.scopes = ["Read", "Execute"];
  x = c.engine.invoke(op, "DecideExecution", Json(["id": x["id"], "decision": Json("approve")]));
  assert(x["status"].get!string == "succeeded" && x["outputsText"].get!string == "text=hi ann", x.toString);
  auto page = c.engine.query(viewer, "Executions", ["$filter": "commandId eq 'hello'"]);
  assert(page.total == 1 && page.rows[0]["commandName"].get!string == "Hello");
  auto ev = c.engine.invoke(op, "PublishEvent", Json(["eventType": Json("x.y"), "data": Json(`{"a":1}`)]));
  assert(ev["executions"].get!long == 0);
  RequestContext cfg = viewer;
  cfg.userId = "cfg";
  cfg.scopes = ["Read", "Execute", "Design", "Configure"];
  auto acc = c.engine.create(cfg, "ServiceAccounts", parseJsonString(`{"id":"ci","name":"CI","scopes":["Execute"]}`));
  assert(acc["secret"].get!string.length >= 40 && acc["usable"].get!bool && acc["scopesText"].get!string == "Read, Execute");
  assert(c.engine.read(cfg, "ServiceAccounts", "ci")["secret"].type == Json.Type.null_, "shown once");
  assert(status(() { c.engine.query(dev, "ServiceAccounts", null); }) == 0, "Read lists them");
  assert(status(() { c.engine.invoke(dev, "RotateSecret", Json(["id": Json("ci")])); }) == 403);
  auto exported = c.engine.invoke(dev, "ExportCatalog", Json(["id": Json("ops")]));
  assert(exported["content"].get!string.canFind(contentFormat));
  assert(status(() { c.engine.query(dev, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["catalogs"].get!long == 3 && stats["executions"].get!long == 1 && stats["accounts"].get!long == 1,
    stats.toString);
  assert(stats["successRatePercent"].get!long == 100 && stats["changesLast24h"].get!long > 0, stats.toString);

  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(viewer, "Catalogs", catalog);
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.msg == "Fehlende Berechtigung (Scope) 'Design'", ex.msg);
  try {
    c.engine.read(viewer, "Executions", "nope");
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.status == 404 && ex.msg == "Ausführung 'nope' wurde nicht gefunden", ex.msg);
  try {
    c.engine.create(dev, "Catalogs", Json(["name": Json("OPS")]));
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.status == 409 && ex.msg == "Katalog mit dem Namen 'OPS' existiert bereits", ex.msg);
}

/// Notifications: failures, approvals for others, own waiting executions, changes; the search.
unittest {
  auto c = newContainer();
  setUpContent(c, system);
  auto ann = as("ann", "Execute");
  auto bob = as("bob", "Execute");
  run(c, ann, "health-check", ["url=https://x.example.com/down"]);
  auto w = run(c, ann, "restart", ["app=shop", "token=t"]);
  auto annNotes = c.ports.notifications.list(t, ann, "en");
  assert(annNotes.any!(n => n.kind == "failedExecution" && n.priority == NotificationPriority.high));
  assert(annNotes.any!(n => n.kind == "waiting" && n.targetId == w.id.value));
  assert(!annNotes.any!(n => n.kind == "approval"), "not for the starter");
  auto bobNotes = c.ports.notifications.list(t, bob, "de");
  assert(bobNotes.any!(n => n.kind == "approval" && n.title == "Restart with approval wartet auf Ihre Genehmigung"),
    bobNotes.map!(n => n.title).array.to!string);
  assert(bobNotes.any!(n => n.kind == "change"), "changes of others");
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "approval"), "Execute only");
  auto hits = c.ports.search.search(t, "restart", 20, as("vic", "Read"));
  assert(hits.length >= 2 && hits[0].type == "command", hits.map!(h => h.type ~ ":" ~ h.id).array.to!string);
  assert(c.ports.search.search(t, "admin", 20, as("vic", "Read")).all!(h => h.type != "user"));
  assert(c.ports.search.search(t, "", 20, as("vic", "Read")).length == 0);
}

/// Demo content and the capabilities.
unittest {
  auto c = newContainer();
  auto r = seedDemoData(c.ports, t, UserId("admin"));
  assert(r.catalogs == 1 && r.commands == 2 && r.inputSets == 3 && r.executions == 7 && r.schedules == 3
      && r.triggers == 2 && r.accounts == 2, resultJson(r).toString);
  assert(failsWith(AplErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("admin")); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.waitingExecutions == 1 && s.failedLast24h == 1 && s.activeSchedules == 2 && s.activeTriggers == 2,
    statisticsRow(s).toString);
  assert(s.succeededLast24h == 5 && s.accounts == 2 && s.customCommands == 2, statisticsRow(s).toString);
  auto notes = c.ports.notifications.list(t, Caller.system("tom.ops"), "en");
  assert(notes.any!(n => n.kind == "approval") && notes.any!(n => n.kind == "failedExecution"),
    notes.map!(n => n.kind).array.to!string);
  auto caps = capabilitiesJson("memory", "jwt", AplPolicy.init);
  assert(caps["stepKinds"].length == 6 && caps["builtInRoles"].length == 5);
}
