/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: programs (unique names,
/// validation, quotas, cascades), the compiler (programs and ad-hoc
/// source, syntax checks, diagnostics in English and German, the compile
/// state of a program), compilation jobs, tenants (onboarding, plan quotas,
/// suspension, offboarding), the scopes (Read / Compile / Develop / Admin),
/// the built-in login (users, roles, profile, password, locks), the OData
/// engine with scope enforcement, notifications, the central search, demo
/// content, housekeeping and every storage backend (MongoDB only with
/// ABAPCOMPILER_TEST_MONGO_URI).
module backend.tests.abap_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.abap_compiler;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private AbapContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new AbapContainer(loadAbapConfig(o, "/nonexistent"), storage,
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

private enum string hello = "REPORT zhello.\nDATA lv_text TYPE string VALUE 'Hello'.\nWRITE / lv_text.\n";
private enum string broken = "REPORT zbroken.\nIF 1 = 1.\n  WRITE 'x'\n";

private ProgramInput program(string name, string source = hello, string type = "report") {
  return ProgramInput(name, "Title of " ~ name, type, "EN", "$TMP", source);
}

private CompileRequest compileOf(string programId, Caller caller, bool checkOnly = false) {
  CompileRequest r;
  r.tenantId = t;
  r.caller = caller;
  r.programId = programId;
  r.checkOnly = checkOnly;
  return r;
}

private CompileRequest adHoc(string source, Caller caller, bool checkOnly = false) {
  CompileRequest r;
  r.tenantId = t;
  r.caller = caller;
  r.sourceCode = source;
  r.checkOnly = checkOnly;
  return r;
}

/// Programs and the compiler, on any storage.
private void developmentFlow(AbapContainer c) {
  with (c.ports) {
    programs.create(createCommand(t, system, "hello", program("ZHELLO")));
    programs.create(createCommand(t, system, "broken", program("ZBROKEN", broken)));
    auto ok = compiler.compile(compileOf("hello", system));
    assert(ok.succeeded && ok.errors == 0 && ok.statements == 3 && ok.generatedCode.length > 0, ok.status);
    assert(ok.programName == "ZHELLO" && ok.sourceCode.length == 0, "program jobs do not copy the source");
    auto bad = compiler.compile(compileOf("broken", system));
    assert(!bad.succeeded && bad.errors >= 2 && bad.generatedCode.length == 0);
    assert(bad.diagnostics.any!(d => d.code == "ABAP-P001"), bad.diagnostics.map!(d => d.code).array.to!string);
    // the compile state of the programs
    auto h = programs.get(t, AbapProgramId("hello"), system);
    assert(h.compileState == CompileState.succeeded && h.lastJobId == ok.id.value && h.compilations == 1);
    auto b = programs.get(t, AbapProgramId("broken"), system);
    assert(b.compileState == CompileState.failed && b.errors == bad.errors);
    // a changed source resets the state
    ProgramInput fix;
    fix.sourceCode = hello;
    programs.update(updateCommand(t, system, "broken", fix, "sourceCode"));
    assert(programs.get(t, AbapProgramId("broken"), system).compileState == CompileState.notCompiled);
    // ad-hoc source, syntax check without code
    auto check = compiler.compile(adHoc(hello, system, true));
    assert(check.succeeded && check.isAdHoc && check.checkOnly && check.generatedCode.length == 0 && check.sourceCode == hello);
    assert(jobs.list(t, system).length == 3);
    // stored with the diagnostics
    auto again = jobs.get(t, bad.id, system);
    assert(again.diagnostics.length == bad.diagnostics.length && again.diagnostics[0].code == bad.diagnostics[0].code);
    // deleting a program removes its jobs
    programs.remove(t, AbapProgramId("hello"), system);
    assert(jobs.list(t, system).length == 2 && !jobs.list(t, system).any!(j => j.programId.value == "hello"));
  }
}

unittest {
  auto c = newContainer();
  developmentFlow(c);
  assert(c.audit.types.canFind("compile.succeeded") && c.audit.types.canFind("compile.failed"), c.audit.types.to!string);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-abap-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  developmentFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  developmentFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) sees the same data
  auto other = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  assert(other.ports.programs.list(t, system).length == 1 && other.ports.jobs.list(t, system).length == 2);
  assert(other.ports.jobs.list(t, system).any!(j => j.diagnostics.length > 0), "diagnostics survive the database");

  auto mongoUri = () @trusted { return environment.get("ABAPCOMPILER_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_abap_compiler_test_" ~ randomUUID.toString[0 .. 8];
    developmentFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Program rules and the scopes of development.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto dev = as("dana", "Develop");
    programs.create(createCommand(t, dev, "p1", program("ZUIM_ONE")));
    assert(failsWith(AbapErrorKind.conflict, () {
        programs.create(createCommand(t, dev, "p2", program("zuim_one")));
      }), "names are unique per tenant (case insensitive)");
    assert(failsWith(AbapErrorKind.invalid, () { programs.create(createCommand(t, dev, "p3", program("1ABC"))); }));
    assert(failsWith(AbapErrorKind.invalid, () {
        programs.create(createCommand(t, dev, "p4", program("ZUIM_TOO_LONG_TOO_LONG_TOO_LONG_TOO_LONG_X")));
      }));
    programs.create(createCommand(t, dev, "ns", program("/UIM/HELLO")));
    assert(failsWith(AbapErrorKind.invalid, () {
        programs.create(createCommand(t, dev, "p5", program("ZUIM_TYPE", hello, "spreadsheet")));
      }));
    // Read may only read, Compile may compile, Develop may change
    auto viewer = as("vic", "Read");
    auto tester = as("tom", "Compile");
    assert(programs.list(t, viewer).length == 2);
    assert(failsWith(AbapErrorKind.forbidden, () {
        programs.create(createCommand(t, viewer, "p6", program("ZUIM_VIEW")));
      }));
    assert(failsWith(AbapErrorKind.forbidden, () { compiler.compile(compileOf("p1", viewer)); }));
    assert(compiler.compile(compileOf("p1", tester)).succeeded);
    assert(compiler.compile(adHoc(broken, tester)).errors > 0);
    assert(failsWith(AbapErrorKind.forbidden, () {
        programs.create(createCommand(t, tester, "p7", program("ZUIM_TEST")));
      }));
    assert(failsWith(AbapErrorKind.invalid, () { compiler.compile(adHoc("", tester)); }), "no source");
    assert(failsWith(AbapErrorKind.notFound, () { compiler.compile(compileOf("nope", tester)); }));
    assert(failsWith(AbapErrorKind.forbidden, () { jobs.remove(t, jobs.list(t, system)[0].id, tester); }));
    jobs.remove(t, jobs.list(t, system)[0].id, dev);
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
    i.maxPrograms = 2;
    tenants.create(createCommand(provider, admin, "acme", i));
    assert(failsWith(AbapErrorKind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(tenants.quotaOf(acme).programs == 2 && tenants.quotaOf(acme).compilationsPerDay == 100);
    programs.create(createCommand(acme, system, "a", program("ZA")));
    programs.create(createCommand(acme, system, "b", program("ZB")));
    assert(failsWith(AbapErrorKind.ruleViolation, () {
        programs.create(createCommand(acme, system, "c", program("ZC")));
      }), "quota");
    assert(failsWith(AbapErrorKind.notFound, () { programs.get(t, AbapProgramId("a"), system); }), "tenants are isolated");
    programs.create(createCommand(t, system, "a", program("ZA")));
    assert(programs.list(t, system).length == 1, "the same id in another tenant");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).programQuota == 2);
    TenantInput suspend;
    suspend.status = "suspended";
    tenants.update(updateCommand(provider, admin, "acme", suspend, "status"));
    assert(!tenants.isActive(acme) && statistics.compute(provider).suspendedTenants == 1);
    LoginRequest login;
    login.tenantId = acme;
    login.username = "admin";
    login.password = "acme admin password";
    assert(failsWith(AbapErrorKind.unauthorized, () { authentication.login(login); }) || failsWith(AbapErrorKind.forbidden,
        () { authentication.login(login); }), "suspended tenants cannot log in");
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(programs.list(acme, system).length == 0 && users.listUsers(acme).length == 0, "offboarded");
  }
}

/// The daily compilation quota of a plan.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  with (c.ports) {
    TenantInput i;
    i.name = "Tiny";
    i.plan = "free";
    i.adminPassword = "tiny admin password";
    i.maxCompilationsPerDay = 2;
    tenants.create(createCommand(TenantId("default"), as("root", "Admin"), "tiny", i));
    auto r = adHoc(hello, system);
    r.tenantId = TenantId("tiny");
    compiler.compile(r);
    compiler.compile(r);
    assert(failsWith(AbapErrorKind.ruleViolation, () { compiler.compile(r); }), "compilations per day");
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
  assert(failsWith(AbapErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "dana";
  login.password = "developer password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Compile", "Develop"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "dana" && ctx.hasScope("Develop"));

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
  assert(failsWith(AbapErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "developer password";
  pw.newPassword = "developer password";
  assert(failsWith(AbapErrorKind.invalid, () { c.ports.authentication.changePassword(pw); }) || failsWith(
      AbapErrorKind.ruleViolation, () { c.ports.authentication.changePassword(pw); }), "a new password");
  pw.newPassword = "a new developer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new developer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(AbapErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new developer password";
  assert(failsWith(AbapErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dana"), notes.map!(n => n.kind).array.to!string);
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(AbapErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(AbapErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(AbapErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("Developer"), Caller.system); }));
  // a custom role
  RoleInput qa;
  qa.name = "Quality";
  qa.scopes = ["Compile"];
  auto role = c.ports.roles.create(createCommand(t, admin, "Quality", qa));
  assert(role.scopes.canFind("Read") && role.scopes.canFind("Compile"), role.scopes.to!string);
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
  dev.scopes = ["Read", "Compile", "Develop"];

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto body_ = Json(["id": Json("hello"), "name": Json("ZHELLO"), "title": Json("Hello"), "sourceCode": Json(hello)]);
  assert(status(() { c.engine.create(viewer, "Programs", body_); }) == 403);
  auto row = c.engine.create(dev, "Programs", body_);
  assert(row["compileState"].get!string == "notCompiled" && row["sourceLines"].get!long == 3, row.toString);
  auto x = c.engine.create(dev, "Programs", Json(["name": Json("ZX"), "compileState": Json("succeeded")]));
  assert(x["compileState"].get!string == "notCompiled", "computed properties are dropped");
  c.engine.remove(dev, "Programs", x["id"].get!string);
  assert(status(() { c.engine.create(dev, "Programs", Json(["name": Json("ZY"), "color": Json("red")])); }) == 400,
    "unknown properties");
  assert(status(() { c.engine.invoke(viewer, "Compile", Json(["programId": Json("hello")])); }) == 403);
  auto job = c.engine.invoke(dev, "Compile", Json(["programId": Json("hello")]));
  assert(job["status"].get!string == "succeeded" && job["generatedCode"].get!string.canFind("WRITE"), job.toString);
  auto failed = c.engine.invoke(dev, "Compile", Json(["sourceCode": Json(broken), "checkOnly": Json(true)]));
  assert(failed["status"].get!string == "failed" && failed["adHoc"].get!bool && failed["errors"].get!long >= 2);
  auto diagnostics = parseJsonString(failed["diagnostics"].get!string);
  assert(diagnostics.length >= 2 && diagnostics[0]["message"].get!string.length > 0);
  auto listed = c.engine.query(viewer, "Jobs", ["$filter": "status eq 'failed'"]);
  assert(listed.total == 1, listed.total.to!string);
  assert(c.engine.read(viewer, "Programs", "hello")["compileState"].get!string == "succeeded");
  assert(status(() { c.engine.query(dev, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["programs"].get!long == 1 && stats["jobs"].get!long == 2 && stats["failedJobsLast24h"].get!long == 1,
    stats.toString);
  assert(stats["successRatePercent"].get!long == 50, stats.toString);

  // German messages: diagnostics and errors
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  auto de = c.engine.invoke(dev, "Compile", Json(["sourceCode": Json("REPORT z.\nENDIF.\n")]));
  assert(de["diagnostics"].get!string.canFind("ohne"), de["diagnostics"].get!string);
  try {
    c.engine.create(dev, "Programs", Json(["name": Json("ZHELLO")]));
    assert(false);
  } catch (EntitySetException e) {
    assert(e.status == 409, e.msg);
  } catch (AbapException e) {
    assert(e.kind == AbapErrorKind.conflict && e.localized("de").length > 0);
  }
}

/// Notifications (failed compilations, changes of others) and the central search.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  with (c.ports) {
    auto dana = as("dana", "Develop");
    programs.create(createCommand(t, dana, "hello", program("ZUIM_HELLO")));
    programs.create(createCommand(t, dana, "broken", program("ZUIM_BROKEN", broken)));
    compiler.compile(compileOf("broken", dana));
    assert(!notifications.list(t, as("dana", "Read"), "en").any!(n => n.kind == "change"), "not the own changes");
    auto notes = notifications.list(t, as("vic", "Read"), "de");
    assert(notes.any!(n => n.kind == "compileFailed" && n.targetId == "broken"), notes.map!(n => n.kind).array.to!string);
    assert(notes.any!(n => n.kind == "change" && n.targetType == "program"), "changes of others");

    auto hits = search.search(t, "zuim", 10, as("vic", "Read"));
    assert(hits.length >= 2 && hits[0].type == "program", hits.map!(x => x.title).array.to!string);
    assert(search.search(t, "lv_text", 10, as("vic", "Read")).any!(x => x.type == "program"), "the source is searched");
    assert(search.search(t, "ZUIM_BROKEN", 10, as("vic", "Read")).any!(x => x.type == "job"));
    assert(!search.search(t, "admin", 10, as("vic", "Read")).any!(x => x.type == "role"));
    assert(search.search(t, "admin", 10, as("root", "Admin")).any!(x => x.type == "role"));
  }
}

/// Demo content, the capabilities and the housekeeping of jobs and the audit log.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"), clock.now);
  assert(r.programs == 5 && r.jobs == 5, resultJson(r).toString);
  assert(failsWith(AbapErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo"), clock.now); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.programs == 5 && s.reports == 4 && s.classPools == 1 && s.failedPrograms == 1 && s.compiledPrograms == 4,
    s.to!string);
  assert(s.jobsLast24h == 5 && s.successRatePercent == 80, s.to!string);
  auto legacy = c.ports.programs.get(t, AbapProgramId("legacy-totals"), system);
  auto legacyJob = c.ports.jobs.get(t, CompilationJobId(legacy.lastJobId), system);
  assert(legacyJob.diagnostics.any!(d => d.code == "ABAP-I001"), "obsolete statements are reported");
  auto caps = capabilitiesJson("memory", "jwt", c.config.policy);
  assert(caps["builtInRoles"].length == 4, caps.toString);
  clock.advance(40 * 86_400);
  auto h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.jobs == 5 && h.logEntries > 0, resultJson(h).toString);
  assert(c.ports.jobs.list(t, system).length == 0);
  assert(c.ports.programs.get(t, AbapProgramId("legacy-totals"), system).compileState == CompileState.succeeded,
    "the programs keep their state");
}
