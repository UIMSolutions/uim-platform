/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// End-to-end flows through the composition root: the organization (team
/// categories, team types, a team hierarchy, members, functions), the
/// responsibilities (contexts, rules, definitions), the agent determination
/// with its log, the scopes (Read / Determine / Maintain / Configure / Admin),
/// the built-in login, the OData engine with scope enforcement, German
/// messages, housekeeping, demo content and every storage backend (MongoDB
/// only with RESPONSIBILITY_TEST_MONGO_URI).
module responsibility_flows;

import std.algorithm : canFind, each, filter, sort;
import std.conv : to;
import std.array : array;
import std.file : exists, rmdirRecurse, tempDir;
import std.path : buildPath;
import std.process : environment;
import std.string : startsWith;
import std.uuid : randomUUID;
import uim.platform.responsibility;

@safe:

private enum string secret = "0123456789abcdef0123456789abcdef";

/// A container over the storage with the built-in login (fast hashing).
private RspContainer newContainer(StorageSetup storage = StorageSetup.init, ManualClock clock = null) {
  Json[string] o;
  o["storage"] = "memory";
  o["authMode"] = "jwt";
  o["jwtSecret"] = secret;
  o["passwordIterations"] = 1000;
  o["persistAuditLog"] = true;
  auto c = new RspContainer(loadRspConfig(o, "/nonexistent"), storage, clock !is null ? clock : new ManualClock(nowStdTime()));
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

private void addMember(RspContainer c, Caller caller, string team, string user, string role, string function_ = "",
  string validFrom = "", string validTo = "") {
  MemberInput m;
  m.teamId = team;
  m.userId = user;
  m.displayName = user;
  m.role = role;
  m.functionId = function_;
  m.validFrom = validFrom;
  m.validTo = validTo;
  c.ports.members.create(createCommand(t, caller, "", m));
}

private void addTeam(RspContainer c, Caller caller, string id, string parent = "", string scope_ = "global",
  string scopeValue = "") {
  TeamInput i;
  i.name = id;
  i.teamTypeId = "pgrp";
  i.parentTeamId = parent;
  i.scope_ = scope_;
  i.scopeValue = scopeValue;
  c.ports.teams.create(createCommand(t, caller, id, i));
}

/// Organization: category "proc", team type "pgrp", function "approver",
/// teams "head" → "buyers" (members ada responsible approver, bob informed).
private void setUpOrganization(RspContainer c, Caller caller) {
  c.ports.categories.create(createCommand(t, caller, "proc", CategoryInput("Procurement", "", "PROC")));
  c.ports.teamTypes.create(createCommand(t, caller, "pgrp", TeamTypeInput("Purchasing group", "", "PGRP", "proc")));
  c.ports.functions.create(createCommand(t, caller, "approver", FunctionInput("Approver", "", "APPR")));
  addTeam(c, caller, "head");
  addTeam(c, caller, "buyers", "head");
  addMember(c, caller, "head", "hanna", "accountable", "approver");
  addMember(c, caller, "buyers", "ada", "responsible", "approver");
  addMember(c, caller, "buyers", "bob", "informed");
}

private ResponsibilityRule addRule(RspContainer c, Caller caller, string id, string type, int priority,
  string team = "", string[] agents = null, string expression = "", string[] functions = null, int maxLevels = 3) {
  RuleInput r;
  r.contextId = "po";
  r.name = id;
  r.ruleType = type;
  r.priority = priority;
  r.teamId = team;
  r.agents = agents;
  r.expression = expression;
  r.functionIds = functions;
  r.maxLevels = maxLevels;
  return c.ports.rules.create(createCommand(t, caller, id, r));
}

/// Responsibilities: context "po" (sap.mm.PurchaseOrder) with a business
/// rule for large orders, the buyers team and a direct fallback.
private void setUpResponsibilities(RspContainer c, Caller caller) {
  c.ports.contexts.create(createCommand(t, caller, "po", ContextInput("PO approval", "", "sap.mm.PurchaseOrder",
      "com.example")));
  addRule(c, caller, "large", "businessRule", 10, "head", null, "amount > 100000 and currency in ('EUR', 'USD')");
  addRule(c, caller, "buyers", "teamBased", 50, "buyers");
  addRule(c, caller, "fallback", "directAssignment", 900, "", ["lead@example.com"]);
}

private DeterminationLog determine(RspContainer c, Caller caller, string attributes, string objectId = "4711",
  bool simulate = false, string at = "") {
  DetermineRequest r;
  r.tenantId = t;
  r.caller = caller;
  r.contextId = "po";
  r.objectId = objectId;
  r.callerApp = "test";
  r.attributes = attributes;
  r.simulate = simulate;
  r.at = at;
  return c.ports.determination.determine(r);
}

/// The organization → responsibilities → determination flow on any storage.
private void responsibilityFlow(RspContainer c) {
  auto mgr = as("max", "Configure"); // Configure implies Maintain
  setUpOrganization(c, mgr);
  setUpResponsibilities(c, mgr);
  auto app = as("app", "Determine");

  auto large = determine(c, app, `{"amount": 250000, "currency": "EUR"}`, "4500000001");
  assert(large.status == DeterminationStatus.success && large.agents == ["hanna"], large.agents.to!string);
  assert(large.ruleId.value == "large" && large.teamId.value == "head" && large.callerApp == "test");
  assert(large.messageKey == "det.found" && large.evaluatedRules == 1);
  // the business rule does not match: the team below it applies (responsible and accountable only)
  auto small = determine(c, app, `{"amount": 900, "currency": "EUR"}`, "4500000002");
  assert(small.agents == ["ada"] && small.ruleId.value == "buyers", small.agents.to!string);
  assert(small.agentDetails.length == 1 && Agent.fromDetail(small.agentDetails[0]).functionId == "approver");

  auto s = c.ports.statistics.compute(t);
  assert(s.categories == 1 && s.teamTypes == 1 && s.teams == 2 && s.activeTeams == 2, statisticsRow(s).toString);
  assert(s.members == 3 && s.validMembers == 3 && s.functions == 1 && s.contexts == 1 && s.rules == 3);
  assert(s.activeRules == 3 && s.determinationsLast24h == 2 && s.failedDeterminationsLast24h == 0);
  auto logs = c.ports.determinationLogs.list(t, as("vic", "Read"));
  assert(logs.length == 2 && logs[0].objectId == "4500000002", "newest first");
}

unittest {
  responsibilityFlow(newContainer());
}

/// Storage backends: the same flow on the JSON file and on SQLite (and MongoDB if configured).
unittest {
  auto dir = buildPath(tempDir, "uim-rsp-flows-" ~ randomUUID.toString);
  scope (exit)
    if (exists(dir))
      () @trusted { rmdirRecurse(dir); }();
  responsibilityFlow(newContainer(createStorage(StorageOptions("file", buildPath(dir, "data.json")))));
  responsibilityFlow(newContainer(createStorage(StorageOptions("sqlite", "", buildPath(dir, "data.db")))));
  // a second process (CLI next to the server) sees the data
  auto other = newContainer(createStorage(StorageOptions("database", "", buildPath(dir, "data.db"))));
  assert(other.ports.determinationLogs.list(t, Caller.system).length == 2);
  auto rule = other.ports.rules.get(t, ResponsibilityRuleId("large"), Caller.system);
  assert(rule.ruleType == RuleType.businessRule && rule.expression.canFind("currency in"));
  assert(other.ports.rules.get(t, ResponsibilityRuleId("fallback"), Caller.system).agents == ["lead@example.com"]);

  auto mongoUri = () @trusted { return environment.get("RESPONSIBILITY_TEST_MONGO_URI", ""); }();
  if (mongoUri.length) {
    auto db = "uim_responsibility_test_" ~ randomUUID.toString[0 .. 8];
    responsibilityFlow(newContainer(createStorage(StorageOptions("mongodb", "", "", mongoUri, db))));
  }
}

/// Organization rules: codes, the hierarchy, members, validity and references.
unittest {
  auto c = newContainer();
  auto system = Caller.system;
  setUpOrganization(c, system);
  // unique codes (case-insensitive)
  assert(failsWith(RspErrorKind.conflict, () {
      c.ports.categories.create(createCommand(t, system, "proc2", CategoryInput("P2", "", "proc")));
    }));
  // the hierarchy has no cycles
  TeamInput move;
  move.parentTeamId = "buyers";
  assert(failsWith(RspErrorKind.ruleViolation, () {
      c.ports.teams.update(updateCommand(t, system, "head", move, "parentTeamId"));
    }), "cycle");
  move.parentTeamId = "head";
  assert(failsWith(RspErrorKind.ruleViolation, () {
      c.ports.teams.update(updateCommand(t, system, "head", move, "parentTeamId"));
    }), "itself");
  // a regional team needs its region
  TeamInput regional;
  regional.name = "EMEA";
  regional.teamTypeId = "pgrp";
  regional.scope_ = "regional";
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.teams.create(createCommand(t, system, "emea", regional)); }));
  regional.scopeValue = "EMEA";
  auto emea = c.ports.teams.create(createCommand(t, system, "emea", regional));
  assert(emea.categoryId.value == "proc", "the category of the team type");
  // members: once per role, a valid period, active functions
  assert(failsWith(RspErrorKind.conflict, () { addMember(c, system, "buyers", "ada", "responsible", "approver"); }));
  addMember(c, system, "buyers", "ada", "consulted");
  assert(failsWith(RspErrorKind.ruleViolation, () {
      addMember(c, system, "buyers", "cleo", "responsible", "", "2026-12-31", "2026-01-01");
    }), "validity range");
  // references block deleting; a team with sub-teams stays
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.teams.remove(t, TeamId("head"), system); }));
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.functions.remove(t, MemberFunctionId("approver"), system); }));
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.teamTypes.remove(t, TeamTypeId("pgrp"), system); }));
  // archived teams take no members; deleting a team removes its members
  c.ports.teams.setStatus(t, TeamId("emea"), "archived", system);
  assert(failsWith(RspErrorKind.ruleViolation, () { addMember(c, system, "emea", "eve", "responsible"); }));
  c.ports.teams.remove(t, TeamId("buyers"), system);
  assert(c.ports.members.list(t, system).length == 1, "only hanna in head");
  c.ports.teams.remove(t, TeamId("head"), system);
}

/// Responsibility rules: rule validation, definitions, scopes, validity, simulation and failures.
unittest {
  auto c = newContainer();
  auto system = Caller.system;
  setUpOrganization(c, system);
  setUpResponsibilities(c, system);
  // rule validation
  assert(failsWith(RspErrorKind.ruleViolation, () { addRule(c, system, "x", "directAssignment", 1); }));
  assert(failsWith(RspErrorKind.ruleViolation, () { addRule(c, system, "x", "teamBased", 1); }), "team");
  assert(failsWith(RspErrorKind.invalid, () { addRule(c, system, "x", "businessRule", 1, "head", null, "amount >"); }));
  assert(failsWith(RspErrorKind.notFound, () { addRule(c, system, "x", "teamBased", 1, "nope"); }));
  ContextInput dup;
  dup.name = "Duplicate";
  dup.objectType = "SAP.MM.PurchaseOrder";
  assert(failsWith(RspErrorKind.conflict, () { c.ports.contexts.create(createCommand(t, system, "dup", dup)); }));

  // hierarchical: escalates from "buyers" (no approver among responsible/accountable after the filter) to "head"
  addRule(c, system, "escalate", "hierarchical", 5, "buyers", null, "", ["approver"], 2);
  c.ports.rules.setStatus(t, ResponsibilityRuleId("large"), "inactive", system);
  auto app = as("app", "Determine");
  // ada is the responsible approver of buyers itself
  assert(determine(c, app, `{}`).agents == ["ada"]);
  c.ports.members.list(t, system).filter!(m => m.userId == "ada").each!(m => c.ports.members.remove(t, m.id, system));
  auto escalated = determine(c, app, `{}`);
  assert(escalated.agents == ["hanna"] && escalated.teamId.value == "head" && escalated.ruleId.value == "escalate",
    escalated.agents.to!string);
  c.ports.rules.remove(t, ResponsibilityRuleId("escalate"), system);
  c.ports.rules.setStatus(t, ResponsibilityRuleId("large"), "active", system);

  // regional definitions win over the plain rules, valid from a date on
  addTeam(c, system, "emea", "", "regional", "EMEA");
  addMember(c, system, "emea", "emil", "responsible");
  DefinitionInput d;
  d.contextId = "po";
  d.name = "EMEA";
  d.teamId = "emea";
  d.scope_ = "regional";
  d.scopeValue = "EMEA";
  d.validFrom = "2030-01-01";
  c.ports.definitions.create(createCommand(t, system, "emea", d));
  auto today = determine(c, app, `{"region": "EMEA", "amount": 10}`);
  assert(today.agents == ["lead@example.com"] && today.ruleId.value == "fallback", today.agents.to!string);
  auto later = determine(c, as("vic", "Read"), `{"region": "emea", "amount": 10}`, "4712", true, "2030-06-01");
  assert(later.agents == ["emil"] && later.definitionId.value == "emea" && later.teamId.value == "emea");
  assert(failsWith(RspErrorKind.forbidden, () { determine(c, as("vic", "Read"), `{}`); }), "Determine");
  assert(c.ports.determinationLogs.list(t, system).length == 3, "simulations are not logged");

  // a definition's rule belongs to the same context
  c.ports.contexts.create(createCommand(t, system, "inv", ContextInput("Invoices", "", "sap.fi.Invoice", "")));
  DefinitionInput other;
  other.contextId = "inv";
  other.name = "wrong";
  other.ruleId = "buyers";
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.definitions.create(createCommand(t, system, "w", other)); }));
  // no agents: the log says why
  auto none = c.ports.determination.determine(DetermineRequest(t, app, "inv", "", "1", "test"));
  assert(none.status == DeterminationStatus.noAgentFound && none.messageKey == "det.noRules");
  // failures are logged, then thrown
  assert(failsWith(RspErrorKind.ruleViolation, () {
      c.ports.determination.determine(DetermineRequest(t, app, "", "sap.unknown.Type", "1", "test"));
    }));
  ContextInput off;
  off.status = "inactive";
  c.ports.contexts.update(updateCommand(t, system, "inv", off, "status"));
  assert(failsWith(RspErrorKind.ruleViolation, () {
      c.ports.determination.determine(DetermineRequest(t, app, "inv", "", "1", "test"));
    }));
  auto logs = c.ports.determinationLogs.list(t, system);
  assert(logs.length == 6 && logs[0].status == DeterminationStatus.error_ && logs[0].messageKey == "rule.contextInactive");
  assert(logs[1].status == DeterminationStatus.error_ && logs[1].messageKey == "rule.noContext");
  // by object type
  auto byType = c.ports.determination.determine(DetermineRequest(t, app, "", "sap.mm.purchaseorder", "9", "test",
      `{"amount": 1}`));
  assert(byType.contextId.value == "po" && byType.agents == ["lead@example.com"]);
  // references
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.contexts.remove(t, ResponsibilityContextId("po"), system); }));
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.teams.remove(t, TeamId("emea"), system); }));
}

/// Scopes: Read reads, Maintain the organization, Configure the responsibilities, Admin users and logs.
unittest {
  auto c = newContainer();
  auto maintain = as("tom", "Maintain");
  auto viewer = as("vic", "Read");
  assert(failsWith(RspErrorKind.forbidden, () { setUpOrganization(c, viewer); }));
  setUpOrganization(c, maintain);
  assert(failsWith(RspErrorKind.forbidden, () { setUpResponsibilities(c, maintain); }), "Configure");
  setUpResponsibilities(c, as("rita", "Configure"));
  assert(c.ports.teams.list(t, viewer).length == 2 && c.ports.rules.list(t, viewer).length == 3);
  assert(failsWith(RspErrorKind.forbidden, () { c.ports.determinationLogs.purge(t, maintain); }), "Admin");
  c.ports.determinationLogs.purge(t, as("adam", "Admin"));
}

/// The built-in login: users, roles, tokens, locks and the last administrator.
unittest {
  auto c = newContainer();
  assert(c.ports.users.ensureAdministrator(t, "admin", "admin password 1"));
  assert(!c.ports.users.ensureAdministrator(t, "admin2", "admin password 2"), "only once");
  CreateUserRequest r;
  r.tenantId = t;
  r.actor = UserId("admin");
  r.id = "rita";
  r.password = "manager password";
  r.roles = ["ResponsibilityManager"];
  c.ports.users.createUser(r);
  r.id = "vic";
  r.password = "viewer password";
  r.roles = [];
  assert(c.ports.users.createUser(r).roles == ["Viewer"], "default role");
  r.id = "weak";
  r.password = "short";
  assert(failsWith(RspErrorKind.invalid, () { c.ports.users.createUser(r); }));

  LoginRequest login;
  login.tenantId = t;
  login.username = "rita";
  login.password = "manager password";
  auto ok = c.ports.authentication.login(login);
  assert(ok.scopes == ["Read", "Determine", "Maintain", "Configure"], ok.scopes.to!string);
  Json claims;
  assert((cast(Hs256TokenVerifier) c.security.verifier).verify(ok.token.accessToken, claims));
  auto ctx = resolveRequestContext("Bearer " ~ ok.token.accessToken, "", "", "default", c.security.verifier);
  assert(ctx.authenticated && ctx.tenantId == "t" && ctx.userId == "rita" && ctx.hasScope("Configure"));

  login.password = "wrong";
  foreach (_; 0 .. 5)
    assert(failsWith(RspErrorKind.unauthorized, () { c.ports.authentication.login(login); }));
  login.password = "manager password";
  assert(failsWith(RspErrorKind.unauthorized, () { c.ports.authentication.login(login); }), "temporarily locked");
  c.ports.users.unlockUser(t, UserAccountId("rita"), UserId("admin"));
  c.ports.authentication.login(login);
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.users.deleteUser(t, UserAccountId("admin"), UserId("admin")); }));
  UpdateUserRequest u;
  u.tenantId = t;
  u.actor = UserId("rita");
  u.id = "admin";
  u.roles = ["Viewer"];
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.users.updateUser(u); }), "last administrator");
  assert(failsWith(RspErrorKind.ruleViolation, () { c.ports.roles.remove(t, RoleId("TeamManager"), Caller.system); }));
  assert(c.audit.types.canFind("login.locked") && c.audit.types.canFind("user.unlocked"));
}

/// The OData engine with scope enforcement and German messages.
unittest {
  auto c = newContainer();
  c.engine.enforceScopes = true;
  setUpOrganization(c, Caller.system);
  setUpResponsibilities(c, Caller.system);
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

  auto teamPayload = Json(["id": Json("west"), "name": Json("West"), "teamTypeId": Json("pgrp"),
      "parentTeamId": Json("head")]);
  assert(status(() { c.engine.create(viewer, "Teams", teamPayload); }) == 403);
  RequestContext tm = viewer;
  tm.userId = "tom";
  tm.scopes = ["Read", "Maintain"];
  auto row = c.engine.create(tm, "Teams", teamPayload);
  assert(row["parentTeamName"].get!string == "head" && row["categoryName"].get!string == "Procurement");
  auto teams = c.engine.query(viewer, "Teams", ["$filter": "parentTeamId eq 'head'"]);
  assert(teams.total == 2, teams.total.to!string);
  assert(status(() { c.engine.create(tm, "Rules", Json(["contextId": Json("po"), "name": Json("x"),
        "ruleType": Json("directAssignment"), "agents": Json("ada")])); }) == 403);
  assert(status(() { c.engine.query(tm, "Users", null); }) == 403);
  // immutable properties are ignored on PATCH (OData engine), the rest applies
  RequestContext rm = viewer;
  rm.userId = "rita";
  rm.scopes = ["Read", "Configure"];
  auto patched = c.engine.update(rm, "Rules", "buyers", Json(["contextId": Json("other"), "priority": Json(40)]));
  assert(patched["contextId"].get!string == "po" && patched["priority"].get!long == 40);

  // determination: Determine logs, Read simulates
  auto params = Json(["contextId": Json("po"), "objectId": Json("4711"),
      "attributes": Json(`{"amount": 500000, "currency": "USD"}`)]);
  assert(status(() { c.engine.invoke(viewer, "DetermineAgents", params); }) == 403);
  auto sim = c.engine.invoke(viewer, "SimulateDetermination", params);
  assert(sim["simulated"].get!bool && sim["agents"].length == 1 && sim["agents"][0].get!string == "hanna" && sim["ruleName"].get!string == "large");
  RequestContext app = viewer;
  app.userId = "app";
  app.scopes = ["Determine"];
  auto logged = c.engine.invoke(app, "DetermineAgents", params);
  assert(logged["status"].get!string == "success" && !logged["simulated"].get!bool, logged.toString);
  assert(logged["message"].get!string == "1 agents determined by rule 'large'", logged["message"].get!string);
  assert(c.engine.query(viewer, "DeterminationLogs", null).total == 1);
  auto stats = c.engine.read(viewer, "Statistics", "");
  assert(stats["teams"].get!long == 3 && stats["determinationsLast24h"].get!long == 1);

  setDefaultLanguage("de");
  scope (exit)
    setDefaultLanguage("en");
  try {
    c.engine.create(viewer, "Teams", teamPayload);
    assert(false);
  } catch (EntitySetException e)
    assert(e.msg == "Fehlende Berechtigung (Scope) 'Maintain'", e.msg);
  try {
    c.engine.read(viewer, "Teams", "nope");
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 404 && e.msg == "Team 'nope' wurde nicht gefunden", e.msg);
  try {
    c.engine.update(tm, "Teams", "head", Json(["parentTeamId": Json("west")]));
    assert(false);
  } catch (EntitySetException e)
    assert(e.status == 422 && e.msg.startsWith("Team 'head' kann nicht unter 'west'"), e.msg);
}

/// Housekeeping: log retention, expired memberships and expired definitions.
unittest {
  auto clock = new ManualClock(nowStdTime());
  auto c = newContainer(StorageSetup.init, clock);
  auto system = Caller.system;
  setUpOrganization(c, system);
  setUpResponsibilities(c, system);
  auto tomorrow = isoDateText(plusDays(clock.now, 1));
  addMember(c, system, "buyers", "temp", "responsible", "", "", tomorrow);
  DefinitionInput d;
  d.contextId = "po";
  d.name = "short";
  d.ruleId = "fallback";
  d.validTo = tomorrow;
  c.ports.definitions.create(createCommand(t, system, "short", d));
  determine(c, as("app", "Determine"), `{"amount": 1}`);

  auto r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.expiredDefinitions == 0 && r.expiredMembers == 0 && r.determinationLogs == 0, resultRow(r).toString);

  clock.advance(3 * 86_400);
  r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.expiredDefinitions == 1 && r.expiredMembers == 0, resultRow(r).toString);
  assert(c.ports.definitions.get(t, ResponsibilityDefinitionId("short"), system).status == DefinitionStatus.inactive);
  assert(c.ports.statistics.compute(t).validMembers == 3, "temp expired");

  clock.advance(400 * 86_400);
  r = c.ports.housekeeping.run(t, UserId("system"));
  assert(r.expiredMembers == 1 && r.determinationLogs == 1 && r.logEntries > 0, resultRow(r).toString);
  assert(c.ports.members.list(t, system).length == 3);
}

/// Demo content and the capabilities.
unittest {
  auto c = newContainer();
  auto r = seedDemoData(c.ports, t, UserId("admin"));
  assert(r.categories == 3 && r.teamTypes == 3 && r.functions == 4 && r.teams == 7 && r.members == 11);
  assert(r.contexts == 3 && r.rules == 6 && r.definitions == 3 && r.determinations == 5);
  assert(failsWith(RspErrorKind.ruleViolation, () { seedDemoData(c.ports, t, UserId("admin")); }));
  auto logs = c.ports.determinationLogs.list(t, Caller.system);
  string[] agentsOf(string objectId) {
    foreach (l; logs)
      if (l.objectId == objectId)
        return l.agents.dup.sort.array;
    assert(false, objectId);
  }

  assert(agentsOf("4500000123") == ["anton.approver@example.com", "berta.buyer@example.com"], "EMEA definition");
  assert(agentsOf("4500000125") == ["procurement.lead@example.com"], "fallback");
  assert(agentsOf("5105600001") == ["ada.ap@example.com"], "escalated to accounts payable");
  assert(agentsOf("INC-0815").length == 0, "only Walldorf");
  auto s = c.ports.statistics.compute(t);
  assert(s.members == 11 && s.validMembers == 10 && s.determinationsLast24h == 5, statisticsRow(s).toString);
  assert(s.failedDeterminationsLast24h == 1 && s.activeDefinitions == 3, statisticsRow(s).toString);
  auto caps = capabilitiesJson("memory", "jwt", RspPolicy.init);
  assert(caps["ruleTypes"].length == 4 && caps["builtInRoles"].length == 5);
}
