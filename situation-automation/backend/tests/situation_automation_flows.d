/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: situation templates
/// (activation, deletion rules), situations (reporting, state machine,
/// assignment, resolution with actions, dismissal, reopening), automation
/// rules (conditions, priorities, auto-resolution), the action catalog,
/// tenants (onboarding, plan quotas, suspension, offboarding), the scopes
/// (Read / Process / Manage / Admin), the built-in login (users, roles,
/// profile, password, locks), the OData engine with scope enforcement,
/// notifications, the central search, demo content, housekeeping, the file
/// storage (rights, limits, offboarding), the web interface and every
/// storage backend (MongoDB only with SITUATION_AUTOMATION_TEST_MONGO_URI).
module backend.tests.situation_automation_flows;

import std.algorithm : all, any, canFind, count, filter, map, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.situation_automation;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private SituationAutomationContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new SituationAutomationContainer(loadSituationAutomationConfig(o, "/nonexistent"), storage,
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

private TemplateInput template_(string name, string severity = "high", int hours = 48) {
  TemplateInput i;
  i.name = name;
  i.category = "procurement";
  i.severity = severity;
  i.entityType = "PurchaseOrder";
  i.resolutionHours = hours;
  return i;
}

private SituationInput situation(string templateId, string name, string context = "", string severity = "") {
  SituationInput i;
  i.situationTemplateId = templateId;
  i.name = name;
  i.entityId = name;
  i.contextData = context;
  i.severity = severity;
  return i;
}

private ActionInput action(string name, string type = "notification", string target = "ops") {
  ActionInput i;
  i.name = name;
  i.actionType = type;
  i.target = target;
  return i;
}

private RuleInput rule(string templateId, string actionId, string name, string field = "", string op = "always",
  string value = "", int priority = 100, bool autoResolve = false) {
  RuleInput i;
  i.situationTemplateId = templateId;
  i.actionId = actionId;
  i.name = name;
  i.conditionField = field;
  i.conditionOperator = op;
  i.conditionValue = value;
  i.priority = priority;
  i.autoResolve = autoResolve;
  return i;
}

/// Template, action and rules; report, automate, process and delete — on any storage.
private void automationFlow(SituationAutomationContainer c) {
  auto expert = as("alex", "Manage");
  auto proc = as("paula", "Process");
  with (c.ports) {
    auto tpl = templates.create(createCommand(t, expert, "late", template_("Late delivery")));
    assert(tpl.status == TemplateStatus.draft && tpl.category == SituationCategory.procurement);
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () {
        situations.create(createCommand(t, proc, "s0", situation("late", "PO 1")));
      }), "drafts detect nothing");
    templates.activate(t, tpl.id, expert);
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { templates.activate(t, tpl.id, expert); }));
    actions.create(createCommand(t, expert, "shift", action("Shift date", "apiCall", "https://s4.example.com/po")));
    actions.create(createCommand(t, expert, "notify", action("Notify purchasing", "email", "purchasing@example.com")));
    rules.create(createCommand(t, expert, "small", rule("late", "shift", "Small delays", "delayDays", "lessOrEqual", "2", 10,
      true)));
    rules.create(createCommand(t, expert, "big", rule("late", "notify", "Big delays", "delayDays", "greaterThan", "2", 20)));

    // a small delay is resolved by the rule at once
    auto s1 = situations.create(createCommand(t, proc, "s1", situation("late", "PO 1", `{"delayDays": 1}`)));
    assert(s1.status == SituationStatus.resolved && s1.resolution == ResolutionType.automatic, s1.to!string);
    assert(s1.ruleId.value == "small" && s1.actionId.value == "shift" && s1.resolvedBy == "automation");
    assert(s1.severity == SituationSeverity.high && s1.entityType == "PurchaseOrder" && s1.dueAt > s1.detectedAt);
    assert(situations.get(t, s1.id, system).isClosed, "persisted");
    // a big delay runs the notification but stays open
    auto s2 = situations.create(createCommand(t, proc, "s2", situation("late", "PO 2", `{"delayDays": 9}`, "critical")));
    assert(s2.status == SituationStatus.open && s2.ruleId.value == "big" && s2.severity == SituationSeverity.critical);
    assert(rules.get(t, AutomationRuleId("big"), system).executions == 1 && rules.get(t, AutomationRuleId("small"), system)
        .lastExecutedAt > 0);
    // processing
    s2 = situations.assign(t, s2.id, "paula", proc);
    s2 = situations.changeStatus(t, s2.id, "inProgress", "calling the supplier", proc);
    assert(s2.status == SituationStatus.inProgress && s2.assignedTo == "paula" && s2.statusMessage == "calling the supplier");
    s2 = situations.escalate(t, s2.id, "supplier does not answer", proc);
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { situations.changeStatus(t, s2.id, "open", "", proc); }),
      "escalated goes back to processing, not to open");
    s2 = situations.resolve(ResolveSituationRequest(t, proc, "s2", "notify", "new date agreed"));
    assert(s2.status == SituationStatus.resolved && s2.resolution == ResolutionType.manual && s2.resolvedBy == "paula");
    SituationInput edit;
    edit.description = "x";
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () {
        situations.update(updateCommand(t, proc, "s2", edit, "description"));
      }), "closed situations are read-only");
    s2 = situations.changeStatus(t, s2.id, "open", "date not confirmed", proc);
    assert(s2.status == SituationStatus.open && s2.resolution == ResolutionType.none && s2.resolvedAt == 0, "reopened");
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { templates.remove(t, tpl.id, expert); }), "open situations");
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { actions.remove(t, SituationActionId("notify"), expert); }),
      "used by a rule");
    situations.dismiss(t, s2.id, "order cancelled", proc);
    templates.remove(t, tpl.id, expert);
    assert(situations.list(t, system).length == 0 && rules.list(t, system).length == 0, "cascade");
    actions.remove(t, SituationActionId("notify"), expert);
  }
}

unittest {
  auto c = newContainer();
  automationFlow(c);
  foreach (e; ["template.created", "template.activated", "action.created", "automationRule.created", "situation.created",
      "automationRule.executed", "situation.automated", "situation.assigned", "situation.statusChanged",
      "situation.escalated", "situation.resolved", "situation.reopened", "situation.dismissed", "template.deleted"])
    assert(c.audit.types.canFind(e), e ~ " in " ~ c.audit.types.to!string);
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-situation-automation-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  automationFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  auto sqlite = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  automationFlow(sqlite);
  sqlite.ports.templates.create(createCommand(t, system, "kept", template_("Kept")));
  // a second process (CLI next to the server) sees the same data
  auto other = newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db"))));
  assert(other.ports.templates.list(t, system).length == 1);

  auto mongoUri = () @trusted { return environment.get("SITUATION_AUTOMATION_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_situation_automation_test_" ~ randomUUID.toString[0 .. 8];
    automationFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Rules: names, JSON, rule order, inactive actions and rules, apply again, deactivation.
unittest {
  auto c = newContainer();
  auto expert = as("alex", "Manage");
  with (c.ports) {
    templates.create(createCommand(t, expert, "late", template_("Late delivery")));
    assert(failsWith(SituationAutomationErrorKind.conflict, () { templates.create(createCommand(t, expert, "late2", template_("LATE DELIVERY"))); }));
    templates.activate(t, SituationTemplateId("late"), expert);
    assert(failsWith(SituationAutomationErrorKind.invalid, () {
        situations.create(createCommand(t, system, "bad", situation("late", "PO", "[1, 2]")));
      }), "context data is an object");
    assert(failsWith(SituationAutomationErrorKind.invalid, () {
        actions.create(createCommand(t, expert, "hook", action("Hook", "webhook", "not a url")));
      }));
    actions.create(createCommand(t, expert, "a1", action("First")));
    auto off = action("Off");
    off.status = "inactive";
    actions.create(createCommand(t, expert, "off", off));
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () {
        rules.create(createCommand(t, expert, "r0", rule("late", "off", "Uses inactive")));
      }), "inactive actions cannot be used");
    assert(failsWith(SituationAutomationErrorKind.notFound, () {
        rules.create(createCommand(t, expert, "r0", rule("nope", "a1", "Unknown template")));
      }));
    assert(failsWith(SituationAutomationErrorKind.invalid, () {
        rules.create(createCommand(t, expert, "r0", rule("late", "a1", "No field", "", "equals", "x")));
      }));
    // the lower priority wins; an inactive rule is skipped
    rules.create(createCommand(t, expert, "later", rule("late", "a1", "Later", "", "always", "", 50)));
    auto first = rule("late", "a1", "First", "supplier", "contains", "acme", 10, true);
    first.status = "inactive";
    rules.create(createCommand(t, expert, "first", first));
    auto s = situations.create(createCommand(t, system, "s1", situation("late", "PO 1", `{"supplier": "ACME Corp"}`)));
    assert(s.ruleId.value == "later" && !s.isClosed);
    RuleInput on;
    on.status = "active";
    rules.update(updateCommand(t, expert, "first", on, "status"));
    s = situations.applyRules(t, s.id, system);
    assert(s.ruleId.value == "first" && s.resolution == ResolutionType.automatic);
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { situations.applyRules(t, s.id, system); }), "closed");
    RuleInput moved;
    moved.situationTemplateId = "other";
    assert(failsWith(SituationAutomationErrorKind.invalid, () {
        rules.update(updateCommand(t, expert, "first", moved, "situationTemplateId"));
      }), "the template of a rule is fixed");
    // a situation no rule matches
    rules.remove(t, AutomationRuleId("later"), expert);
    auto x = situations.create(createCommand(t, system, "s2", situation("late", "PO 2", `{"supplier": "Other"}`)));
    assert(x.ruleId.isNull && x.status == SituationStatus.open);
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { situations.applyRules(t, x.id, system); }));
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { situations.resolve(ResolveSituationRequest(t, system,
        "s2", "off", "")); }), "inactive actions cannot resolve");
    templates.deactivate(t, SituationTemplateId("late"), expert);
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () {
        situations.create(createCommand(t, system, "s3", situation("late", "PO 3")));
      }), "inactive templates detect nothing");
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { templates.deactivate(t, SituationTemplateId("late"), expert); }));
  }
}

/// Scopes: Read reads, Process processes situations, Manage maintains templates, actions and rules.
unittest {
  auto c = newContainer();
  with (c.ports) {
    auto viewer = as("vic", "Read");
    auto proc = as("paula", "Process");
    auto expert = as("alex", "Manage");
    assert(failsWith(SituationAutomationErrorKind.forbidden, () { templates.create(createCommand(t, proc, "late", template_("Late"))); }));
    templates.create(createCommand(t, expert, "late", template_("Late")));
    assert(failsWith(SituationAutomationErrorKind.forbidden, () { templates.activate(t, SituationTemplateId("late"), proc); }));
    templates.activate(t, SituationTemplateId("late"), expert);
    assert(failsWith(SituationAutomationErrorKind.forbidden, () { actions.create(createCommand(t, proc, "a", action("A"))); }));
    assert(failsWith(SituationAutomationErrorKind.forbidden, () {
        situations.create(createCommand(t, viewer, "s", situation("late", "PO")));
      }));
    auto s = situations.create(createCommand(t, proc, "s", situation("late", "PO")));
    assert(templates.list(t, viewer).length == 1 && situations.get(t, s.id, viewer).status == SituationStatus.open);
    assert(failsWith(SituationAutomationErrorKind.forbidden, () { situations.assign(t, s.id, "vic", viewer); }));
    assert(failsWith(SituationAutomationErrorKind.forbidden, () { situations.dismiss(t, s.id, "", viewer); }));
    assert(failsWith(SituationAutomationErrorKind.forbidden, () { situations.remove(t, s.id, proc); }), "deleting needs Manage");
    situations.remove(t, s.id, expert);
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
    i.maxTemplates = 2;
    tenants.create(createCommand(provider, admin, "acme", i));
    assert(failsWith(SituationAutomationErrorKind.forbidden, () { tenants.list(t, admin); }), "the registry lives in the provider tenant");
    auto acme = TenantId("acme");
    assert(users.listUsers(acme).length == 1 && roles.list(acme, system).length == 4);
    assert(tenants.quotaOf(acme).templates == 2 && tenants.quotaOf(acme).rules == 10);
    templates.create(createCommand(acme, system, "a", template_("A")));
    templates.create(createCommand(acme, system, "b", template_("B")));
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { templates.create(createCommand(acme, system, "c", template_("C"))); }), "quota");
    assert(failsWith(SituationAutomationErrorKind.notFound, () { templates.get(t, SituationTemplateId("a"), system); }), "tenants are isolated");
    templates.create(createCommand(t, system, "a", template_("A")));
    assert(templates.list(t, system).length == 1, "the same id in another tenant");
    assert(notifications.list(acme, as("acme-admin", "Admin"), "en").any!(n => n.kind == "quota"));
    assert(statistics.compute(acme).templateQuota == 2);
    TenantInput suspend;
    suspend.status = "suspended";
    tenants.update(updateCommand(provider, admin, "acme", suspend, "status"));
    assert(!tenants.isActive(acme) && statistics.compute(provider).suspendedTenants == 1);
    LoginRequest login;
    login.tenantId = acme;
    login.username = "admin";
    login.password = "acme admin password";
    assert(failsWith(SituationAutomationErrorKind.unauthorized, () { authentication.login(login); }) || failsWith(SituationAutomationErrorKind.forbidden,
        () { authentication.login(login); }), "suspended tenants cannot log in");
    tenants.remove(provider, TenantEntryId("acme"), admin);
    assert(templates.list(acme, system).length == 0 && users.listUsers(acme).length == 0, "offboarded");
  }
}

/// The rule quota of a plan counts active rules only.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  with (c.ports) {
    TenantInput i;
    i.name = "Tiny";
    i.plan = "free";
    i.adminPassword = "tiny admin password";
    i.maxRules = 1;
    tenants.create(createCommand(TenantId("default"), as("root", "Admin"), "tiny", i));
    auto tiny = TenantId("tiny");
    templates.create(createCommand(tiny, system, "late", template_("Late")));
    actions.create(createCommand(tiny, system, "a", action("A")));
    rules.create(createCommand(tiny, system, "r1", rule("late", "a", "R1")));
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { rules.create(createCommand(tiny, system, "r2", rule("late", "a", "R2"))); }));
    auto off = rule("late", "a", "R2");
    off.status = "inactive";
    rules.create(createCommand(tiny, system, "r2", off));
    RuleInput on;
    on.status = "active";
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { rules.update(updateCommand(tiny, system, "r2", on, "status")); }));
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
  r.roles = ["AutomationExpert"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(SituationAutomationErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "dana";
  login.password = "developer password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Process", "Manage"], ok.scopes.to!string);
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
  assert(failsWith(SituationAutomationErrorKind.unauthorized, () { c.ports.authentication.changePassword(pw); }));
  pw.currentPassword = "developer password";
  pw.newPassword = "developer password";
  assert(failsWith(SituationAutomationErrorKind.invalid, () { c.ports.authentication.changePassword(pw); }) || failsWith(
      SituationAutomationErrorKind.ruleViolation, () { c.ports.authentication.changePassword(pw); }), "a new password");
  pw.newPassword = "a new developer password";
  c.ports.authentication.changePassword(pw);
  login.password = "a new developer password";
  c.ports.authentication.login(login);

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(SituationAutomationErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "a new developer password";
  assert(failsWith(SituationAutomationErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  auto admin = as("admin", "Admin");
  auto notes = c.ports.notifications.list(t, admin, "en");
  assert(notes.any!(n => n.kind == "lockedUser" && n.targetId == "dana"), notes.map!(n => n.kind).array.to!string);
  assert(!c.ports.notifications.list(t, as("vic", "Read"), "en").any!(n => n.kind == "lockedUser"), "admins only");
  c.ports.users.unlockUser(t, UserAccountId("dana"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("dana");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("AutomationExpert"), Caller.system); }));
  // a custom role
  RoleInput qa;
  qa.name = "Quality";
  qa.scopes = ["Process"];
  auto role = c.ports.roles.create(createCommand(t, admin, "Quality", qa));
  assert(role.scopes.canFind("Read") && role.scopes.canFind("Process"), role.scopes.to!string);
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
  RequestContext proc = viewer;
  proc.userId = "paula";
  proc.scopes = ["Read", "Process"];
  RequestContext expert = viewer;
  expert.userId = "alex";
  expert.scopes = ["Read", "Process", "Manage"];

  int status(scope void delegate() @safe dg) {
    try
      dg();
    catch (EntitySetException e)
      return e.status;
    return 0;
  }

  auto body_ = Json(["id": Json("late"), "name": Json("Late delivery"), "category": Json("procurement"),
      "severity": Json("high"), "resolutionHours": Json(48), "labels": Json([Json("po"), Json("supplier")])]);
  assert(status(() { c.engine.create(proc, "SituationTemplates", body_); }) == 403);
  auto row = c.engine.create(expert, "SituationTemplates", body_);
  assert(row["status"].get!string == "draft" && row["labelsText"].get!string == "po, supplier" && row["openSituations"].get!long == 0,
    row.toString);
  auto x = c.engine.create(expert, "SituationTemplates", Json(["name": Json("X"), "status": Json("active")]));
  assert(x["status"].get!string == "draft", "computed properties are dropped");
  c.engine.remove(expert, "SituationTemplates", x["id"].get!string);
  assert(status(() { c.engine.create(expert, "SituationTemplates", Json(["name": Json("Y"), "color": Json("red")])); }) == 400,
    "unknown properties");
  assert(status(() { c.engine.invoke(proc, "ActivateTemplate", Json(["id": Json("late")])); }) == 403);
  assert(c.engine.invoke(expert, "ActivateTemplate", Json(["id": Json("late")]))["status"].get!string == "active");
  c.engine.create(expert, "SituationActions", Json(["id": Json("notify"), "name": Json("Notify"), "actionType": Json("email"),
      "target": Json("ops@example.com")]));
  auto r = c.engine.create(expert, "AutomationRules", Json(["id": Json("small"), "situationTemplateId": Json("late"),
      "actionId": Json("notify"), "name": Json("Small"), "conditionField": Json("delayDays"),
      "conditionOperator": Json("lessThan"), "conditionValue": Json("3"), "autoResolve": Json(true)]));
  assert(r["condition"].get!string == "delayDays < 3" && r["actionName"].get!string == "Notify"
      && r["situationTemplateName"].get!string == "Late delivery", r.toString);
  auto s = c.engine.create(proc, "Situations", Json(["id": Json("s1"), "situationTemplateId": Json("late"),
      "name": Json("PO 1"), "contextData": Json(`{"delayDays": 1}`)]));
  assert(s["status"].get!string == "resolved" && s["ruleName"].get!string == "Small" && s["resolution"].get!string == "automatic",
    s.toString);
  auto s2 = c.engine.create(proc, "Situations", Json(["id": Json("s2"), "situationTemplateId": Json("late"),
      "name": Json("PO 2"), "contextData": Json(`{"delayDays": 8}`)]));
  assert(s2["status"].get!string == "open" && s2["nextStatuses"].get!string == "inProgress,escalated,resolved,dismissed"
      && s2["situationTemplateName"].get!string == "Late delivery" && s2["dueAt"].type == Json.Type.string);
  assert(status(() { c.engine.invoke(viewer, "AssignSituation", Json(["id": Json("s2"), "user": Json("paula")])); }) == 403);
  assert(c.engine.invoke(proc, "AssignSituation", Json(["id": Json("s2"), "user": Json("paula")]))["assignedTo"].get!string == "paula");
  assert(status(() { c.engine.invoke(proc, "SetSituationStatus", Json(["id": Json("s2"), "status": Json("open")])); }) == 422);
  auto resolved = c.engine.invoke(proc, "ResolveSituation", Json(["id": Json("s2"), "actionId": Json("notify"),
      "message": Json("done")]));
  assert(resolved["status"].get!string == "resolved" && resolved["actionName"].get!string == "Notify");
  auto tplRow = c.engine.read(viewer, "SituationTemplates", "late");
  assert(tplRow["situations"].get!long == 2 && tplRow["rules"].get!long == 1 && tplRow["automationPercent"].get!long == 50,
    tplRow.toString);
  auto listed = c.engine.query(viewer, "Situations", ["$filter": "situationTemplateId eq 'late' and status eq 'resolved'"]);
  assert(listed.total == 2);
  assert(c.engine.read(viewer, "SituationActions", "notify")["executions"].get!long == 1);
  assert(status(() { c.engine.query(expert, "Users", null); }) == 403);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["templates"].get!long == 1 && stats["resolvedSituations"].get!long == 2 && stats["automationPercent"].get!long == 50
      && stats["ruleExecutions"].get!long == 1, stats.toString);

  // German messages
  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(expert, "SituationTemplates", body_);
    assert(false);
  } catch (EntitySetException e) {
    assert(e.status == 409 && e.msg.canFind("existiert bereits"), e.msg);
  } catch (SituationAutomationException e) {
    assert(e.kind == SituationAutomationErrorKind.conflict && e.localized("de").length > 0);
  }
}

/// Notifications (escalated, overdue, critical, assigned, changes of others) and the central search.
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  with (c.ports) {
    auto expert = as("alex", "Manage");
    templates.create(createCommand(t, expert, "late", template_("Late delivery", "high", 4)));
    templates.activate(t, SituationTemplateId("late"), expert);
    situations.create(createCommand(t, expert, "s1", situation("late", "PO 4500001234", "", "critical")));
    assert(!notifications.list(t, as("alex", "Read"), "en").any!(n => n.kind == "change"), "not the own changes");
    auto notes = notifications.list(t, as("vic", "Read"), "de");
    assert(notes.any!(n => n.kind == "situationCritical"), notes.map!(n => n.kind).array.to!string);
    assert(notes.any!(n => n.kind == "change" && n.targetType == "situation" && n.targetId == "s1"), "changes of others");
    situations.assign(t, SituationId("s1"), "paula", expert);
    notes = notifications.list(t, as("paula", "Read"), "en");
    assert(notes.any!(n => n.kind == "situationAssigned") && !notes.any!(n => n.kind == "situationCritical"));
    clock.advance(5 * 3600);
    notes = notifications.list(t, as("vic", "Read"), "en");
    assert(notes[0].kind == "situationOverdue" && notes[0].title == "Situation 'PO 4500001234' is overdue", notes[0].title);
    situations.escalate(t, SituationId("s1"), "no answer", expert);
    notes = notifications.list(t, as("vic", "Read"), "en");
    assert(notes[0].kind == "situationEscalated" && !notes.any!(n => n.kind == "situationOverdue"));
    assert(notes.any!(n => n.title == "Situation escalated: PO 4500001234 (Late delivery)"), notes.map!(n => n.title).array.to!string);

    auto hits = search.search(t, "late", 10, as("vic", "Read"));
    assert(hits.length >= 1 && hits[0].type == "template", hits.map!(x => x.title).array.to!string);
    assert(search.search(t, "4500001234", 10, as("vic", "Read")).any!(x => x.type == "situation" && x.situationTemplateId == "late"));
    assert(search.search(t, "purchaseorder", 10, as("vic", "Read")).any!(x => x.type == "template"));
    assert(!search.search(t, "admin", 10, as("vic", "Read")).any!(x => x.type == "role"));
    assert(search.search(t, "admin", 10, as("root", "Admin")).any!(x => x.type == "role"));
    assert(search.search(TenantId("other"), "late", 10, as("vic", "Read")).length == 0, "the own tenant only");
  }
}

/// Demo content, the capabilities and the housekeeping (escalation of overdue situations, retention).
unittest {
  auto clock = new ManualClock(parseIsoTime("2026-06-01"));
  auto c = newContainer(StorageSetup.init, clock);
  auto r = seedDemoData(c.ports, t, UserId("demo"), clock.now);
  assert(r.templates == 5 && r.situations == 9 && r.actions == 6 && r.rules == 5, resultJson(r).toString);
  assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("demo"), clock.now); }));
  auto s = c.ports.statistics.compute(t);
  assert(s.activeTemplates == 4 && s.draftTemplates == 1 && s.autoResolvedSituations == 3 && s.resolvedSituations == 4
      && s.dismissedSituations == 1 && s.escalatedSituations == 1 && s.inProgressSituations == 1 && s.openSituations == 4, s.to!string);
  assert(s.automationPercent == 75 && s.criticalSituations == 1 && s.ruleExecutions == 7, s.to!string);
  auto caps = capabilitiesJson("memory", "jwt", c.config.policy);
  assert(caps["builtInRoles"].length == 4, caps.toString);
  // after 10 days every open situation is overdue; after 100 days the closed ones are purged
  clock.advance(10 * 86_400);
  auto h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.escalated == 3 && h.situations == 0, resultJson(h).toString);
  assert(c.ports.statistics.compute(t).escalatedSituations == 4);
  clock.advance(100 * 86_400);
  h = c.ports.housekeeping.run(t, UserId("system"));
  assert(h.situations == 5 && h.logEntries > 0 && h.escalated == 0, resultJson(h).toString);
  assert(c.ports.situations.list(t, system).length == 4);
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
/// (Read / Process for the own files / Manage), limits, the audit trail and
/// offboarding of a tenant.
unittest {
  auto c = newContainer();
  c.bootstrapTenant("default");
  auto ada = as("ada", "Process"), bob = as("bob", "Process"), vic = as("vic", "Read"), net = as("net", "Manage");
  with (c.ports) {
    assert(failsWith(SituationAutomationErrorKind.forbidden, () { files.upload(uploadOf(t, vic, "a.txt", "x")); }), "Read cannot upload");
    assert(failsWith(SituationAutomationErrorKind.invalid, () { files.upload(uploadOf(t, ada, "a.txt", "")); }), "empty");
    assert(failsWith(SituationAutomationErrorKind.invalid, () { files.upload(uploadOf(t, ada, "a.txt", "x", "a/../b")); }), "folder");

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
    assert(failsWith(SituationAutomationErrorKind.forbidden, () { files.update(rename); }), "only the owner or Manage");
    rename.caller = ada;
    rename.folder = "archive";
    auto renamed = files.update(rename);
    assert(renamed.name == "q2.pdf" && renamed.folder == "archive" && renamed.path == "archive/q2.pdf");
    rename.name = "bad/name";
    assert(failsWith(SituationAutomationErrorKind.invalid, () { files.update(rename); }));

    assert(failsWith(SituationAutomationErrorKind.forbidden, () { files.remove(t, f.id, bob); }));
    files.remove(t, f.id, net);
    assert(failsWith(SituationAutomationErrorKind.notFound, () { files.download(t, f.id, vic); }) && !c.fileContents.exists(t, f.id.value));
    assert(failsWith(SituationAutomationErrorKind.notFound, () { files.get(TenantId("other"), f.id, vic); }), "tenants are isolated");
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
  auto c = new SituationAutomationContainer(loadSituationAutomationConfig(o, "/nonexistent"));
  c.audit.log = false;
  auto ada = as("ada", "Process");
  with (c.ports) {
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { files.upload(uploadOf(t, ada, "big.bin", "0123456789X")); }));
    files.upload(uploadOf(t, ada, "a.bin", "0123456789"));
    assert(failsWith(SituationAutomationErrorKind.ruleViolation, () { files.upload(uploadOf(t, ada, "b.bin", "012345")); }), "tenant quota");
    files.upload(uploadOf(t, ada, "c.bin", "01234"));
    assert(files.usage(t, ada).percent == 100);
  }
}

/// File storage on the file system and through the file document store.
unittest {
  auto dir = buildPath(tempDir, "sa-flow-files-" ~ randomUUID.toString);
  scope (exit)
    () @trusted { if (exists(dir)) rmdirRecurse(dir); }();
  Json[string] o;
  o["storage"] = "file";
  o["dataFile"] = buildPath(dir, "data.json");
  o["fileDirectory"] = buildPath(dir, "files");
  auto c = new SituationAutomationContainer(loadSituationAutomationConfig(o, "/nonexistent"));
  c.audit.log = false;
  assert(c.fileContents.location == buildPath(dir, "files"));
  auto f = c.ports.files.upload(uploadOf(t, system, "a.txt", "persisted"));
  // a second container over the same files sees metadata and content
  auto again = new SituationAutomationContainer(loadSituationAutomationConfig(o, "/nonexistent"));
  again.audit.log = false;
  assert(again.ports.files.download(t, f.id, as("vic", "Read")).content == cast(const(ubyte)[]) "persisted");
}

/// The web interface: pages with non-ASCII names, forms with the rights of
/// the caller, the CSRF check and the state changes of a situation.
unittest {
  import vibe.http.common : HTTPMethod;
  import vibe.http.router : URLRouter;
  import vibe.http.server : createTestHTTPServerRequest, createTestHTTPServerResponse, TestHTTPResponseMode;
  import vibe.inet.url : URL;
  import vibe.stream.memory : createMemoryOutputStream;

  // the real clock: the tokens of the requests must be valid now
  Json[string] o = ["storage": Json("memory"), "authMode": Json("jwt"), "jwtSecret": Json(secret),
    "passwordIterations": Json(1000), "defaultTenant": Json("t")];
  auto c = new SituationAutomationContainer(loadSituationAutomationConfig(o, "/nonexistent"));
  c.audit.log = false;
  c.bootstrapTenant("t");
  auto router = new URLRouter;
  new WebController(c.ports, c.security, WebOptions("/ui")).registerRoutes(router);

  enum csrf = "0123456789abcdef0123";
  string[string] tokens;
  foreach (user, role; ["vic": "Viewer", "paula": "SituationProcessor", "alex": "AutomationExpert"]) {
    CreateUserRequest u;
    u.tenantId = t;
    u.actor = UserId("root");
    u.id = user;
    u.displayName = "Özan Übel";
    u.password = "a long password";
    u.roles = [role];
    c.ports.users.createUser(u);
    LoginRequest l;
    l.tenantId = t;
    l.username = user;
    l.password = u.password;
    tokens[user] = c.ports.authentication.login(l).token.accessToken;
  }

  string call(HTTPMethod method, string user, string path, string[string] form = null, string sent = csrf) @trusted {
    auto req = createTestHTTPServerRequest(URL("http://localhost" ~ path), method);
    req.headers["Authorization"] = "Bearer " ~ tokens[user];
    req.cookies["sa_csrf"] = csrf;
    if (method == HTTPMethod.POST)
      req.form["_csrf"] = sent;
    foreach (k, v; form)
      req.form[k] = v;
    auto sink = createMemoryOutputStream();
    auto res = createTestHTTPServerResponse(sink, null, TestHTTPResponseMode.bodyOnly);
    router.handleRequest(req, res);
    return (cast(const(char)[]) sink.data).idup;
  }

  string get(string user, string path) {
    return call(HTTPMethod.GET, user, path);
  }

  void post(string user, string path, string[string] form = null, string sent = csrf) {
    call(HTTPMethod.POST, user, path, form, sent);
  }

  // a name that starts with an umlaut renders the whole page
  auto home = get("vic", "/ui");
  assert(home.canFind("ÖÜ") && home.canFind("</html>"), "the page is complete");

  with (c.ports) {
    post("vic", "/ui/templates", ["name": "Outage"]);
    post("paula", "/ui/templates", ["name": "Outage"]);
    post("alex", "/ui/templates", ["name": "Outage"], "wrong token 12345678");
    assert(templates.list(t, system).length == 0, "maintaining needs Manage and the CSRF token");
    post("alex", "/ui/templates", ["name": "Outage", "severity": "high", "resolutionHours": "x"]);
    assert(templates.list(t, system).length == 0, "not a number");
    post("alex", "/ui/templates", ["name": "Outage", "severity": "high", "resolutionHours": "8"]);
    auto tpl = templates.list(t, system)[0];
    assert(tpl.severity == SituationSeverity.high && tpl.resolutionHours == 8);
    post("alex", "/ui/templates/" ~ tpl.id.value ~ "/activate");
    post("alex", "/ui/actions", ["name": "Call", "actionType": "notification", "target": "ops"]);
    auto act = actions.list(t, system)[0];
    post("alex", "/ui/rules", ["name": "Short", "situationTemplateId": tpl.id.value, "actionId": act.id.value,
      "conditionField": "minutes", "conditionOperator": "lessThan", "conditionValue": "5", "autoResolve": "1"]);
    auto rule_ = rules.list(t, system)[0];
    assert(rule_.autoResolve && rule_.priority == 100);
    post("alex", "/ui/rules/" ~ rule_.id.value, ["name": "Short", "actionId": act.id.value,
      "conditionField": "minutes", "conditionOperator": "lessThan", "conditionValue": "5", "autoResolve": "1", "priority": "7"]);
    assert(rules.list(t, system)[0].priority == 7);

    post("vic", "/ui/situations", ["name": "S", "situationTemplateId": tpl.id.value]);
    assert(situations.list(t, system).length == 0, "raising needs Process");
    post("paula", "/ui/situations", ["name": "S", "situationTemplateId": tpl.id.value, "contextData": `{"minutes": 30}`]);
    auto s = situations.list(t, system)[0];
    auto path = "/ui/situations/" ~ s.id.value;
    assert(s.status == SituationStatus.open && s.severity == SituationSeverity.high);
    assert(get("paula", path).canFind("/status") && !get("vic", path).canFind("<form"), "readers get no forms");
    assert(!get("paula", path).canFind("/delete") && get("alex", path).canFind("/delete"));

    post("paula", path ~ "/assign", ["assignedTo": "paula"]);
    post("paula", path ~ "/status", ["status": "inProgress"]);
    s = situations.get(t, s.id, system);
    assert(s.assignedTo == "paula" && s.status == SituationStatus.inProgress);
    post("paula", path ~ "/status", ["status": "resolved", "actionId": act.id.value, "message": "done"]);
    s = situations.get(t, s.id, system);
    assert(s.status == SituationStatus.resolved && s.actionId == act.id && s.statusMessage == "done");
    post("paula", path ~ "/delete");
    assert(situations.list(t, system).length == 1, "deleting needs Manage");
    post("alex", path ~ "/delete");
    assert(situations.list(t, system).length == 0);
  }
}
