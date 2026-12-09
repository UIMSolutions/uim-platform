/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: applications,
/// components and advisories; scans (new, resolved and reopened findings,
/// risk); the remediation (status, assignee, false positives, exceptions
/// with four eyes, expiry by the housekeeping); component imports; the
/// scopes (Read / Scan / Remediate / Configure / Admin), the built-in
/// login, the OData engine with scope enforcement, German messages,
/// notifications, the central search, demo content and every storage
/// backend (MongoDB only with AUTOMATION_PILOT_TEST_MONGO_URI).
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

/// The advisory catalog, a production Java shop (Log4j 2.14.1, Spring
/// 5.3.15, a fixed Jackson) and a staging Node.js UI (lodash 4.17.15).
private void setUpInventory(AplContainer c, Caller caller) {
  with (c.ports) {
    advisories.loadCatalog(t, caller);
    applications.create(createCommand(t, caller, "shop", ApplicationInput("Shop", "", "production", "critical", "java",
        "acme/prod", "", "team-shop", [])));
    applications.create(createCommand(t, caller, "ui", ApplicationInput("Storefront", "", "staging", "medium", "nodejs",
        "", "", "", [])));
    components.create(createCommand(t, caller, "log4j", ComponentInput("shop", "maven",
        "org.apache.logging.log4j:log4j-core", "2.14.1", "Apache-2.0", true)));
    components.create(createCommand(t, caller, "spring", ComponentInput("shop", "maven",
        "org.springframework:spring-beans", "5.3.15", "Apache-2.0", true)));
    components.create(createCommand(t, caller, "jackson", ComponentInput("shop", "maven",
        "com.fasterxml.jackson.core:jackson-databind", "2.13.4.2", "Apache-2.0", false)));
    components.create(createCommand(t, caller, "lodash", ComponentInput("ui", "npm", "lodash", "4.17.15", "MIT", true)));
  }
}

private Finding findingOf(AplContainer c, string application, string advisory) {
  foreach (f; c.ports.findings.list(t, system))
    if (f.applicationId.value == application && f.advisoryId.value == advisory)
      return f;
  return Finding.init;
}

private Finding[] activeOf(AplContainer c, string application) {
  return c.ports.findings.list(t, system).filter!(f => f.applicationId.value == application && f.isActive).array;
}

/// Inventory → scan → upgrade → rescan → downgrade → rescan, on any storage.
private void scanFlow(AplContainer c, ManualClock clock) {
  setUpInventory(c, system);
  with (c.ports) {
    auto s = scanning.scan(t, AppId("shop"), ScanTrigger.manual, system);
    assert(s.componentsScanned == 3 && s.newFindings == 5 && s.resolvedFindings == 0, scanRow(s, "").toString);
    assert(s.criticalCount == 3 && s.mediumCount == 2 && s.riskScore == 34, scanRow(s, "").toString);
    auto log4shell = findingOf(c, "shop", "CVE-2021-44228");
    assert(!log4shell.isNull && log4shell.severity == Severity.critical && log4shell.cvssScore == 10.0);
    assert(log4shell.installedVersion == "2.14.1" && log4shell.fixedVersion == "2.15.0" && log4shell.packageName.canFind("log4j"));
    assert(log4shell.dueAt == plusDays(log4shell.firstDetectedAt, 7), "critical: 7 days");
    assert(findingOf(c, "shop", "CVE-2020-36518").isNull, "jackson 2.13.4.2 is fixed");
    assert(applications.get(t, AppId("shop"), system).lastScannedAt > 0);
    auto risk = applications.risks(t)["shop"];
    assert(risk.score == 34 && risk.highest == Severity.critical && risk.active == 5);

    // a second scan changes nothing
    clock.advance(60);
    s = scanning.scan(t, AppId("shop"), ScanTrigger.manual, system);
    assert(s.newFindings == 0 && s.resolvedFindings == 0 && s.activeFindings == 5);

    // upgrade Log4j: three of the four Log4j findings are resolved
    components.update(updateCommand(t, system, "log4j", ComponentInput("", "", "", "2.17.0"), "version_"));
    clock.advance(60);
    s = scanning.scan(t, AppId("shop"), ScanTrigger.manual, system);
    assert(s.resolvedFindings == 3 && s.activeFindings == 2 && s.riskScore == 12, scanRow(s, "").toString);
    log4shell = findingOf(c, "shop", "CVE-2021-44228");
    assert(log4shell.status == FindingStatus.resolved && log4shell.resolvedAt > 0);

    // downgrade again: reopened, due anew
    components.update(updateCommand(t, system, "log4j", ComponentInput("", "", "", "2.14.1"), "version_"));
    clock.advance(86_400);
    s = scanning.scan(t, AppId("shop"), ScanTrigger.manual, system);
    assert(s.reopenedFindings == 3 && s.newFindings == 0 && s.activeFindings == 5);
    log4shell = findingOf(c, "shop", "CVE-2021-44228");
    assert(log4shell.status == FindingStatus.open && log4shell.resolvedAt == 0);
    assert(log4shell.dueAt == plusDays(log4shell.lastSeenAt, 7), "the SLA starts again");

    auto all = scanning.scanAll(t, system);
    assert(all.applications == 2 && all.newFindings == 2 && all.activeFindings == 7, resultJson(all).toString);
    assert(scanning.list(t, system).length == 6);
  }
}

unittest {
  auto clock = new ManualClock(nowStdTime());
  scanFlow(newContainer(StorageSetup.init, clock), clock);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-avr-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  auto clock = new ManualClock(nowStdTime());
  scanFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json"))), clock), clock);
  clock = new ManualClock(nowStdTime());
  scanFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))), clock), clock);
  // a second process (CLI next to the server) sees the data
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  assert(other.ports.applications.list(t, system).length == 2);
  assert(other.ports.components.listOf(t, AppId("shop"), system).length == 3);
  assert(other.ports.advisories.get(t, AdvisoryId("cve-2021-44228"), system).cvssScore == 10.0, "ids are canonical");
  assert(activeOf(other, "shop").length == 5 && other.ports.scanning.list(t, system).length == 6);

  auto mongoUri = () @trusted { return environment.get("AUTOMATION_PILOT_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_automation_pilot_test_" ~ randomUUID.toString[0 .. 8];
    clock = new ManualClock(nowStdTime());
    scanFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db)), clock), clock);
  }
}

/// Inventory rules: unique names and packages, fixed attributes, advisory ids, cascades.
unittest {
  auto c = newContainer();
  setUpInventory(c, system);
  with (c.ports) {
    assert(failsWith(AplErrorKind.conflict, () {
        applications.create(createCommand(t, system, "", ApplicationInput("SHOP", "", "test")));
      }), "application names are unique");
    assert(failsWith(AplErrorKind.conflict, () {
        components.create(createCommand(t, system, "", ComponentInput("shop", "maven", "org.springframework:spring-beans",
          "5.3.18")));
      }), "one component per package");
    assert(failsWith(AplErrorKind.invalid, () {
        components.create(createCommand(t, system, "", ComponentInput("shop", "maven", "x:y", "latest")));
      }), "versions start with a digit");
    assert(failsWith(AplErrorKind.notFound, () {
        components.create(createCommand(t, system, "", ComponentInput("ghost", "npm", "lodash", "1.0.0")));
      }));
    assert(failsWith(AplErrorKind.invalid, () {
        components.update(updateCommand(t, system, "lodash", ComponentInput("", "", "underscore"), "name"));
      }), "the package is fixed");
    // advisories: canonical ids, severity from the score, ranges
    auto a = advisories.create(createCommand(t, system, "cve-2026-12345", AdvisoryInput("Test", "", "", 7.1, "", "npm",
        "left-pad", ">=1.0.0 <1.3.0", "1.3.0")));
    assert(a.id.value == "CVE-2026-12345" && a.severity == Severity.high);
    assert(failsWith(AplErrorKind.invalid, () {
        advisories.create(createCommand(t, system, "log4shell", AdvisoryInput("x", "", "", 1, "", "npm", "x", "<1")));
      }));
    assert(failsWith(AplErrorKind.invalid, () {
        advisories.create(createCommand(t, system, "CVE-2026-1111", AdvisoryInput("x", "", "", 1, "", "npm", "x", "~1")));
      }), "invalid range");
    assert(failsWith(AplErrorKind.conflict, () {
        advisories.create(createCommand(t, system, "CVE-2021-44228", AdvisoryInput("x", "", "", 1, "", "npm", "x", "<1")));
      }));
    assert(advisories.loadCatalog(t, system) == 0, "the catalog is loaded once");

    // cascades: a component takes its findings, an application everything
    scanning.scan(t, AppId("shop"), ScanTrigger.manual, system);
    scanning.scan(t, AppId("ui"), ScanTrigger.manual, system);
    components.remove(t, ComponentId("spring"), system);
    assert(findingOf(c, "shop", "CVE-2022-22965").isNull && activeOf(c, "shop").length == 4);
    advisories.remove(t, AdvisoryId("cve-2021-45105"), system);
    assert(activeOf(c, "shop").length == 3);
    applications.remove(t, AppId("shop"), system);
    assert(components.list(t, system).length == 1 && findings.list(t, system).all!(f => f.applicationId.value == "ui"));
    assert(scanning.list(t, system).length == 1);
  }
  assert(c.audit.types.canFind("scan.completed") && c.audit.types.canFind("application.deleted"));
}

/// Remediation: status changes, false positives, exceptions with four eyes and expiry.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  setUpInventory(c, system);
  auto dev = as("dev", "Remediate");
  auto mia = as("mia", "Configure");
  with (c.ports) {
    scanning.scan(t, AppId("shop"), ScanTrigger.manual, system);
    auto spring = findingOf(c, "shop", "CVE-2022-22965");
    auto f = findings.update(updateCommand(t, dev, spring.id.value, FindingInput("dev", "2030-01-31", "Sprint 12"),
        "assignee", "dueAt", "note"));
    assert(f.assignee == "dev" && isoDateText(f.dueAt) == "2030-01-31" && f.note == "Sprint 12");
    f = findings.setStatus(t, spring.id, "IN_PROGRESS", "", dev);
    assert(f.status == FindingStatus.inProgress && f.isActive);
    assert(failsWith(AplErrorKind.ruleViolation, () { findings.setStatus(t, spring.id, "accepted", "", dev); }));
    assert(failsWith(AplErrorKind.invalid, () {
        findings.setStatus(t, findingOf(c, "shop", "CVE-2021-44228").id, "falsePositive", " ", dev);
      }), "false positives need a note");
    assert(failsWith(AplErrorKind.ruleViolation, () {
        findings.create(createCommand(t, system, "", FindingInput("x")));
      }), "scans create findings");

    // a false positive survives scans; a manually resolved finding is reopened by the next scan
    auto yaml = findingOf(c, "shop", "CVE-2021-45105");
    findings.setStatus(t, yaml.id, "falsePositive", "No recursive lookups configured", dev);
    auto other = findingOf(c, "shop", "CVE-2021-44832");
    findings.setStatus(t, other.id, "resolved", "", dev);
    auto s = scanning.scan(t, AppId("shop"), ScanTrigger.manual, system);
    assert(s.reopenedFindings == 1 && s.activeFindings == 4);
    assert(findings.get(t, yaml.id, system).status == FindingStatus.falsePositive);

    // exceptions: requested, four eyes, accepted until expiry
    auto log4shell = findingOf(c, "shop", "CVE-2021-44228");
    auto expires = isoDateText(plusDays(clock.now, 30));
    auto e = exceptions.create(createCommand(t, dev, "", ExceptionInput(log4shell.id.value,
        "JNDI lookups are disabled by system property", expires)));
    assert(e.status == ExceptionStatus.requested && e.applicationId == AppId("shop") && e.createdBy == UserId("dev"));
    assert(failsWith(AplErrorKind.conflict, () {
        exceptions.create(createCommand(t, dev, "", ExceptionInput(log4shell.id.value, "again", expires)));
      }), "one open request per finding");
    assert(failsWith(AplErrorKind.ruleViolation, () {
        exceptions.create(createCommand(t, dev, "", ExceptionInput(yaml.id.value, "x", expires)));
      }), "false positives need no exception");
    assert(failsWith(AplErrorKind.ruleViolation, () {
        exceptions.create(createCommand(t, dev, "", ExceptionInput(spring.id.value, "x", isoDateText(plusDays(clock.now, -1)))));
      }), "expiry in the past");
    assert(failsWith(AplErrorKind.ruleViolation, () {
        exceptions.create(createCommand(t, dev, "", ExceptionInput(spring.id.value, "x", isoDateText(plusDays(clock.now, 400)))));
      }), "at most maxExceptionDays");
    assert(failsWith(AplErrorKind.forbidden, () { exceptions.decide(t, e.id, "approve", "", dev); }));
    auto own = exceptions.create(createCommand(t, mia, "", ExceptionInput(spring.id.value, "Patched in the proxy",
        expires)));
    assert(failsWith(AplErrorKind.ruleViolation, () { exceptions.decide(t, own.id, "approve", "", mia); }),
      "four eyes");
    exceptions.decide(t, own.id, "reject", "Upgrade instead", as("boss", "Configure"));
    assert(exceptions.get(t, own.id, system).status == ExceptionStatus.rejected);
    assert(failsWith(AplErrorKind.ruleViolation, () { exceptions.decide(t, own.id, "approve", "", mia); }),
      "decided once");

    e = exceptions.decide(t, e.id, "approve", "Until the next release", mia);
    assert(e.status == ExceptionStatus.approved && e.decidedBy == "mia" && e.decisionNote == "Until the next release");
    auto accepted = findings.get(t, log4shell.id, system);
    assert(accepted.status == FindingStatus.accepted && accepted.exceptionId == e.id && !accepted.isActive);
    assert(failsWith(AplErrorKind.ruleViolation, () { findings.setStatus(t, log4shell.id, "open", "", dev); }));
    assert(failsWith(AplErrorKind.ruleViolation, () {
        exceptions.update(updateCommand(t, dev, e.id.value, ExceptionInput("", "changed"), "justification"));
      }), "decided exceptions are fixed");
    s = scanning.scan(t, AppId("shop"), ScanTrigger.manual, system);
    assert(findings.get(t, log4shell.id, system).status == FindingStatus.accepted, "scans keep accepted findings");
    assert(s.activeFindings == 3);

    // expiry by the housekeeping: the finding is open again
    clock.advance(31 * 86_400);
    auto h = housekeeping.run(t, UserId("system"));
    assert(h.expiredExceptions == 1 && h.reopenedFindings == 1, resultJson(h).toString);
    assert(exceptions.get(t, e.id, system).status == ExceptionStatus.expired);
    assert(findings.get(t, log4shell.id, system).status == FindingStatus.open);

    // revocation
    auto again = exceptions.create(createCommand(t, dev, "", ExceptionInput(log4shell.id.value, "Second try",
        isoDateText(plusDays(clock.now, 10)))));
    exceptions.decide(t, again.id, "approve", "", mia);
    assert(failsWith(AplErrorKind.ruleViolation, () { exceptions.decide(t, again.id, "reject", "", mia); }));
    exceptions.decide(t, again.id, "revoke", "Exploit published", mia);
    assert(findings.get(t, log4shell.id, system).status == FindingStatus.open);
    assert(statisticsRow(statistics.compute(t))["approvedExceptions"].get!long == 0);
  }
  assert(c.audit.types.canFind("exception.approved") && c.audit.types.canFind("exception.expired"));
  assert(c.audit.types.canFind("finding.status"));
}

/// Component imports (SBOM): add, upgrade, replace, scan; bad lines change nothing.
unittest {
  auto c = newContainer();
  setUpInventory(c, system);
  with (c.ports) {
    scanning.scan(t, AppId("ui"), ScanTrigger.manual, system);
    assert(activeOf(c, "ui").length == 2, "lodash 4.17.15: two advisories");
    auto r = components.importComponents(ImportCommand(t, as("ci", "Scan"), "ui", "npm", [
        "lodash@4.17.21", "minimist@1.2.5", "npm:@babel/core@7.24.0", "", "lodash@4.17.21"
      ]));
    assert(r.updated == 1 && r.created == 2 && r.unchanged == 0 && r.scanId.length, resultJson(r).toString);
    assert(r.newFindings == 1 && r.resolvedFindings == 2, resultJson(r).toString);
    assert(scanning.get(t, ScanId(r.scanId), system).trigger == ScanTrigger.pipeline);
    assert(failsWith(AplErrorKind.invalid, () {
        components.importComponents(ImportCommand(t, system, "ui", "npm", ["express@4.18.2", "broken"]));
      }));
    assert(components.listOf(t, AppId("ui"), system).length == 3, "nothing imported");
    r = components.importComponents(ImportCommand(t, system, "ui", "npm", ["lodash@4.17.21"], true, false));
    assert(r.unchanged == 1 && r.removed == 2 && r.scanId.length == 0 && components.listOf(t, AppId("ui"), system).length == 1);
    assert(findingOf(c, "ui", "CVE-2021-44906").isNull, "the findings of removed components go");
    assert(failsWith(AplErrorKind.forbidden, () {
        components.importComponents(ImportCommand(t, as("vic", "Read"), "ui", "npm", ["lodash@4.17.21"]));
      }));
  }
}

/// Scopes: Read reads, Scan scans, Remediate works on findings, Configure maintains.
unittest {
  auto c = newContainer();
  setUpInventory(c, system);
  auto viewer = as("vic", "Read");
  auto ci = as("ci", "Scan");
  auto dev = as("dev", "Remediate");
  with (c.ports) {
    assert(applications.list(t, viewer).length == 2 && advisories.list(t, viewer).length >= 15);
    assert(failsWith(AplErrorKind.forbidden, () { scanning.scan(t, AppId("shop"), ScanTrigger.manual, viewer); }));
    scanning.scan(t, AppId("shop"), ScanTrigger.manual, ci);
    auto f = findingOf(c, "shop", "CVE-2022-22965");
    assert(failsWith(AplErrorKind.forbidden, () { findings.setStatus(t, f.id, "inProgress", "", ci); }));
    findings.setStatus(t, f.id, "inProgress", "", dev);
    assert(failsWith(AplErrorKind.forbidden, () {
        applications.update(updateCommand(t, dev, "shop", ApplicationInput("", "x"), "description"));
      }));
    assert(failsWith(AplErrorKind.forbidden, () { advisories.loadCatalog(t, dev); }));
    applications.update(updateCommand(t, as("mia", "Configure"), "shop", ApplicationInput("", "x"), "description"));
    assert(failsWith(AplErrorKind.forbidden, () { search.search(t, "x", 10, Caller.withScopes("nobody", [])); }));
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
  assert(ok.scopes == ["Read", "Scan", "Remediate"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "dev" && ctx.hasScope("Remediate"));

  // the own profile and password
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
  // the administrator sees the lock and the failed logins in the notifications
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
  assert(failsWith(AplErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("ScanOperator"), Caller.system); }));
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement, actions, statistics and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  setUpInventory(c, Caller.system);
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

  auto app = parseJsonString(`{"id":"billing","name":"Billing","environment":"production","criticality":"high",
    "runtime":"java","labels":["finance"]}`);
  assert(status(() { c.engine.create(viewer, "Applications", app); }) == 403);
  RequestContext manager = viewer;
  manager.userId = "mia";
  manager.scopes = ["Read", "Scan", "Remediate", "Configure"];
  auto row = c.engine.create(manager, "Applications", app);
  assert(row["riskLevel"].get!string == "none" && row["labelsText"].get!string == "finance", row.toString);
  auto comp = c.engine.create(manager, "Components", parseJsonString(
      `{"applicationId":"billing","ecosystem":"maven","name":"org.yaml:snakeyaml","version":"1.30","license":"Apache-2.0"}`));
  assert(comp["packageUrl"].get!string == "pkg:maven/org.yaml/snakeyaml@1.30" && comp["activeFindings"].get!long == 0);
  assert(status(() { c.engine.update(manager, "Components", comp["id"].get!string, Json(["name": Json("x:y")])); }) == 400,
    "the package is fixed");
  assert(status(() { c.engine.query(manager, "Users", null); }) == 403);

  RequestContext ci = viewer;
  ci.userId = "ci";
  ci.scopes = ["Read", "Scan"];
  auto scan = c.engine.invoke(ci, "RunScan", Json(["applicationId": Json("billing")]));
  assert(scan["newFindings"].get!long == 1 && scan["applicationName"].get!string == "Billing", scan.toString);
  comp = c.engine.read(viewer, "Components", comp["id"].get!string);
  assert(comp["highestSeverity"].get!string == "critical" && comp["recommendedVersion"].get!string == "2.0", comp.toString);
  auto imported = c.engine.invoke(ci, "ImportComponents", Json(["applicationId": Json("billing"),
      "ecosystem": Json("maven"), "components": Json([Json("org.yaml:snakeyaml@2.2")])]));
  assert(imported["updated"].get!long == 1 && imported["resolvedFindings"].get!long == 1, imported.toString);
  c.engine.invoke(ci, "RunScan", Json(["applicationId": Json("shop")]));

  auto page = c.engine.query(viewer, "Findings", ["$filter": "applicationId eq 'shop' and active eq true",
      "$orderby": "cvssScore desc"]);
  assert(page.total == 5 && page.rows[0]["advisoryId"].get!string == "CVE-2021-44228", page.rows[0].toString);
  assert(page.rows[0]["exploited"].get!bool && page.rows[0]["applicationName"].get!string == "Shop");
  assert(page.rows[0]["title"].get!string.startsWith("Log4Shell") && page.rows[0]["environment"].get!string == "production");
  auto fid = page.rows[0]["id"].get!string;
  assert(status(() { c.engine.create(manager, "Findings", Json(["note": Json("x")])); }) >= 400);
  RequestContext dev = viewer;
  dev.userId = "dev";
  dev.scopes = ["Read", "Scan", "Remediate"];
  auto patched = c.engine.update(dev, "Findings", fid, Json(["assignee": Json("dev"), "dueAt": Json("2030-06-30T23:59:59Z")]));
  assert(patched["assignee"].get!string == "dev" && patched["dueAt"].get!string.startsWith("2030-06-30"), patched.toString);
  assert(status(() { c.engine.invoke(viewer, "SetFindingStatus", Json(["id": Json(fid), "status": Json("inProgress")])); }) == 403);
  auto progressed = c.engine.invoke(dev, "SetFindingStatus", Json(["id": Json(fid), "status": Json("inProgress")]));
  assert(progressed["status"].get!string == "inProgress" && progressed["active"].get!bool);
  auto requested = c.engine.create(dev, "Exceptions", parseJsonString(`{"findingId":"` ~ fid ~ `",
    "justification":"WAF rule blocks JNDI strings","expiresAt":"` ~ isoTimeText(plusDays(nowStdTime(), 20)) ~ `"}`));
  assert(requested["status"].get!string == "requested" && requested["severity"].get!string == "critical");
  assert(requested["requestedBy"].get!string == "dev" && requested["packageName"].get!string.canFind("log4j"));
  auto decided = c.engine.invoke(manager, "DecideException", Json(["id": requested["id"], "decision": Json("approve"),
      "note": Json("ok")]));
  assert(decided["status"].get!string == "approved" && decided["decidedBy"].get!string == "mia");
  auto shop = c.engine.read(viewer, "Applications", "shop");
  assert(shop["activeFindings"].get!long == 4 && shop["criticalCount"].get!long == 2 && shop["componentCount"].get!long == 3,
    shop.toString);
  auto advisory = c.engine.read(viewer, "Advisories", "CVE-2022-22965");
  assert(advisory["affectedApplications"].get!long == 1 && advisory["cvssScore"].get!double == 9.8);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["applications"].get!long == 3 && stats["acceptedFindings"].get!long == 1 && stats["scans"].get!long == 3,
    stats.toString);
  assert(stats["criticalFindings"].get!long == 2 && stats["changesLast24h"].get!long > 0, stats.toString);

  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(viewer, "Applications", app);
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.msg == "Fehlende Berechtigung (Scope) 'Configure'", ex.msg);
  try {
    c.engine.read(viewer, "Findings", "nope");
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.status == 404 && ex.msg == "Befund 'nope' wurde nicht gefunden", ex.msg);
  try {
    c.engine.create(manager, "Applications", Json(["name": Json("SHOP")]));
    assert(false);
  } catch (EntitySetException ex)
    assert(ex.status == 409 && ex.msg == "Anwendung mit dem Namen 'SHOP' existiert bereits", ex.msg);
}

/// Notifications: critical and overdue findings, exceptions, unscanned applications, changes of others; the search.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  setUpInventory(c, as("mia", "Configure"));
  with (c.ports) {
    scanning.scan(t, AppId("shop"), ScanTrigger.manual, as("mia", "Configure"));
    auto mine = notifications.list(t, as("mia", "Configure"), "en");
    assert(!mine.any!(n => n.kind == "change"), "own changes are no news");
    assert(mine.filter!(n => n.kind == "criticalFinding").array.length == 3);
    auto critical = mine.filter!(n => n.kind == "criticalFinding" && n.title.startsWith("CVE-2021-44228")).array;
    assert(critical.length == 1 && critical[0].priority == NotificationPriority.high && critical[0].parentId == "shop");
    assert(critical[0].description.canFind("2.15.0"), critical[0].description);
    auto others = notifications.list(t, as("vic", "Read"), "de");
    assert(others.any!(n => n.kind == "change" && n.title == "Anwendung angelegt: Shop"), others.map!(n => n.title).array.to!string);
    assert(others.any!(n => n.kind == "change" && n.title == "Scan abgeschlossen: Shop"));

    auto log4shell = findingOf(c, "shop", "CVE-2021-44228");
    exceptions.create(createCommand(t, as("dev", "Remediate"), "", ExceptionInput(log4shell.id.value, "Mitigated",
        isoDateText(plusDays(clock.now, 60)))));
    assert(notifications.list(t, as("mia", "Configure"), "en").any!(n => n.kind == "exceptionRequested"));
    assert(!notifications.list(t, as("dev", "Remediate"), "en").any!(n => n.kind == "exceptionRequested"),
      "for deciders only");

    clock.advance(8 * 86_400);
    auto later = notifications.list(t, as("vic", "Read"), "en");
    auto overdue = later.filter!(n => n.kind == "overdueFinding").array;
    assert(overdue.length == 3 && overdue.all!(n => n.priority == NotificationPriority.high), "production");
    auto unscanned = later.filter!(n => n.kind == "unscannedApp").array;
    assert(unscanned.length == 2 && unscanned.any!(n => n.targetId == "ui" && n.description.canFind("never")),
      unscanned.map!(n => n.description).array.to!string);
    assert(!later.any!(n => n.kind == "change"), "older than a day");

    auto hits = search.search(t, "CVE-2021-44228", 10, as("vic", "Read"));
    assert(hits.length >= 1 && hits[0].type == "advisory" && hits[0].id == "CVE-2021-44228", hits.to!string);
    assert(hits.any!(h => h.type == "finding" && h.parentId == "shop"));
    hits = search.search(t, "log4j", 20, as("vic", "Read"));
    assert(hits.any!(h => h.type == "component" && h.id == "log4j") && hits.any!(h => h.type == "advisory"));
    assert(search.search(t, "storefront", 10, as("vic", "Read"))[0].id == "ui");
    assert(!search.search(t, "admin", 10, as("vic", "Read")).any!(h => h.type == "role"), "roles: admins only");
    assert(search.search(t, "admin", 10, as("root", "Admin")).any!(h => h.type == "role" && h.id == "Administrator"));
    assert(search.search(t, "  ", 10, as("vic", "Read")).length == 0);
  }
}

/// Demo content and the capabilities.
unittest {
  auto c = newContainer();
  auto r = seedDemoData(c.ports, t, UserId("admin"));
  assert(r.applications == 5 && r.components == 18 && r.advisories == advisoryCatalog.length + 1 && r.scans == 5,
    resultJson(r).toString);
  assert(r.findings == 15 && r.exceptions == 2, resultJson(r).toString);
  assert(failsWith(AplErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("admin")); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.activeFindings == 10 && s.criticalFindings == 4 && s.highFindings == 3 && s.mediumFindings == 3,
    statisticsRow(s).toString);
  assert(s.resolvedFindings == 3 && s.acceptedFindings == 1 && s.falsePositives == 1 && s.riskScore == 61,
    statisticsRow(s).toString);
  assert(s.pendingExceptions == 1 && s.approvedExceptions == 1 && s.unscannedApplications == 1, statisticsRow(s).toString);
  auto notes = c.ports.notifications.list(t, Caller.system("admin"), "en");
  assert(notes.any!(n => n.kind == "criticalFinding") && notes.any!(n => n.kind == "exceptionExpiring"));
  assert(notes.any!(n => n.kind == "exceptionRequested"));
  auto caps = capabilitiesJson("memory", "jwt", AplPolicy.init);
  assert(caps["severities"].length == 5 && caps["builtInRoles"].length == 5);
}
