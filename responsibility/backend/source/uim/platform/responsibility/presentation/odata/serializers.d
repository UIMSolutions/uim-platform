/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names of referenced resources, counts) are passed in by the engine,
/// which computes them once per request. Messages of determinations are
/// rendered in the caller's language. Password hashes are never part of a
/// row.
module uim.platform.responsibility.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// ISO 8601 date-time (seconds, UTC) or null for 0.
Json isoTime(long stdTime) {
  auto text = isoTimeText(stdTime);
  return text.length > 0 ? Json(text) : Json(null);
}

Json texts(const string[] values) {
  auto a = Json.emptyArray;
  foreach (v; values)
    a ~= Json(v);
  return a;
}

/// Empty text → null (optional values and references).
Json textOrNull(string value) {
  return value.length > 0 ? Json(value) : Json(null);
}

private Json auditRow(E)(const E e) {
  auto j = Json.emptyObject;
  j["id"] = e.id.value;
  j["tenantId"] = e.tenantId.value;
  j["createdAt"] = isoTime(e.createdAt);
  j["createdBy"] = e.createdBy.value;
  j["updatedAt"] = isoTime(e.updatedAt);
  j["updatedBy"] = e.updatedBy.value;
  return j;
}

private void list(ref Json j, string name, const string[] values, string separator = ", ") {
  j[name] = texts(values);
  j[name ~ "Text"] = values.join(separator);
}

// ── organization ──────────────────────────────────────────────────────────

Json categoryRow(const TeamCategory c, long teamTypes, long teams) {
  auto j = auditRow(c);
  j["name"] = c.name;
  j["description"] = c.description;
  j["code"] = textOrNull(c.code);
  j["teamTypeCount"] = teamTypes;
  j["teamCount"] = teams;
  return j;
}

Json teamTypeRow(const TeamType t, string categoryName, long teams) {
  auto j = auditRow(t);
  j["name"] = t.name;
  j["description"] = t.description;
  j["code"] = textOrNull(t.code);
  j["categoryId"] = t.categoryId.value;
  j["categoryName"] = textOrNull(categoryName);
  j["teamCount"] = teams;
  return j;
}

/// Derived facts of a team.
struct TeamFacts {
  string teamTypeName;
  string categoryName;
  string parentTeamName;
  string path; /// "CFO Office / Finance / Accounts Payable"
  long members;
  long validMembers;
  long children;
  long usage; /// rules and definitions
}

Json teamRow(const Team t, const TeamFacts f) {
  auto j = auditRow(t);
  j["name"] = t.name;
  j["description"] = t.description;
  j["teamTypeId"] = textOrNull(t.teamTypeId.value);
  j["teamTypeName"] = textOrNull(f.teamTypeName);
  j["categoryId"] = textOrNull(t.categoryId.value);
  j["categoryName"] = textOrNull(f.categoryName);
  j["parentTeamId"] = textOrNull(t.parentTeamId.value);
  j["parentTeamName"] = textOrNull(f.parentTeamName);
  j["path"] = f.path.length ? f.path : t.name;
  j["status"] = cast(string) t.status;
  j["scope"] = cast(string) t.scope_;
  j["scopeValue"] = textOrNull(t.scopeValue);
  j["email"] = textOrNull(t.email);
  j["memberCount"] = f.members;
  j["validMemberCount"] = f.validMembers;
  j["childCount"] = f.children;
  j["usageCount"] = f.usage;
  return j;
}

Json memberRow(const TeamMember m, string teamName, string functionName, long now) {
  auto j = auditRow(m);
  j["teamId"] = m.teamId.value;
  j["teamName"] = textOrNull(teamName);
  j["userId"] = m.userId;
  j["displayName"] = m.displayName;
  j["email"] = textOrNull(m.email);
  j["functionId"] = textOrNull(m.functionId.value);
  j["functionName"] = textOrNull(functionName);
  j["role"] = cast(string) m.role;
  j["validFrom"] = textOrNull(validityText(m.validFrom));
  j["validTo"] = textOrNull(validityText(m.validTo, true));
  j["valid"] = m.isValidAt(now);
  return j;
}

Json functionRow(const MemberFunction f, long members) {
  auto j = auditRow(f);
  j["name"] = f.name;
  j["description"] = f.description;
  j["code"] = textOrNull(f.code);
  j["status"] = cast(string) f.status;
  j["memberCount"] = members;
  return j;
}

// ── responsibilities ──────────────────────────────────────────────────────

Json contextRow(const ResponsibilityContext c, long rules, long definitions, long determinations) {
  auto j = auditRow(c);
  j["name"] = c.name;
  j["description"] = c.description;
  j["objectType"] = c.objectType;
  j["namespace"] = textOrNull(c.namespace_);
  j["status"] = cast(string) c.status;
  j["ruleCount"] = rules;
  j["definitionCount"] = definitions;
  j["determinationCount"] = determinations;
  return j;
}

Json ruleRow(const ResponsibilityRule r, string contextName, string teamName, long definitions) {
  auto j = auditRow(r);
  j["contextId"] = r.contextId.value;
  j["contextName"] = textOrNull(contextName);
  j["name"] = r.name;
  j["description"] = r.description;
  j["ruleType"] = cast(string) r.ruleType;
  j["status"] = cast(string) r.status;
  j["priority"] = r.priority;
  j["teamId"] = textOrNull(r.teamId.value);
  j["teamName"] = textOrNull(teamName);
  list(j, "agents", r.agents);
  list(j, "functionIds", r.functionIds);
  list(j, "roles", r.roles);
  j["expression"] = textOrNull(r.expression);
  j["maxLevels"] = r.maxLevels;
  j["definitionCount"] = definitions;
  return j;
}

Json definitionRow(const ResponsibilityDefinition d, string contextName, string ruleName, string teamName, long now) {
  auto j = auditRow(d);
  j["contextId"] = d.contextId.value;
  j["contextName"] = textOrNull(contextName);
  j["name"] = d.name;
  j["description"] = d.description;
  j["ruleId"] = textOrNull(d.ruleId.value);
  j["ruleName"] = textOrNull(ruleName);
  j["teamId"] = textOrNull(d.teamId.value);
  j["teamName"] = textOrNull(teamName);
  j["status"] = cast(string) d.status;
  j["scope"] = cast(string) d.scope_;
  j["scopeValue"] = textOrNull(d.scopeValue);
  j["priority"] = d.priority;
  j["validFrom"] = textOrNull(validityText(d.validFrom));
  j["validTo"] = textOrNull(validityText(d.validTo, true));
  list(j, "functionIds", d.functionIds);
  j["effective"] = d.status == DefinitionStatus.active && d.isValidAt(now);
  return j;
}

/// Names of the objects a determination refers to.
struct DeterminationNames {
  string context;
  string rule;
  string definition;
  string team;
}

/// "Ada Ap <ada@example.com> · responsible · approver · ap"
string agentDetailText(string detail) {
  auto a = Agent.fromDetail(detail);
  string[] parts = [a.displayName.length && a.displayName != a.userId ? a.displayName ~ " (" ~ a.userId ~ ")" : a.userId];
  if (a.teamId.length)
    parts ~= [cast(string) a.role, a.functionId.length ? a.functionId : "–", a.teamId];
  return parts.join(" · ");
}

Json determinationRow(const DeterminationLog l, const DeterminationNames n, bool simulated, string language) {
  auto j = auditRow(l);
  j["contextId"] = textOrNull(l.contextId.value);
  j["contextName"] = textOrNull(n.context);
  j["objectType"] = textOrNull(l.objectType);
  j["objectId"] = textOrNull(l.objectId);
  j["callerApp"] = textOrNull(l.callerApp);
  j["attributes"] = textOrNull(l.attributes);
  j["status"] = cast(string) l.status;
  list(j, "agents", l.agents);
  auto details = l.agentDetails.map!(d => agentDetailText(d)).array;
  list(j, "agentDetails", details, "\n");
  j["ruleId"] = textOrNull(l.ruleId.value);
  j["ruleName"] = textOrNull(n.rule);
  j["definitionId"] = textOrNull(l.definitionId.value);
  j["definitionName"] = textOrNull(n.definition);
  j["teamId"] = textOrNull(l.teamId.value);
  j["teamName"] = textOrNull(n.team);
  j["evaluatedRules"] = l.evaluatedRules;
  j["message"] = l.messageKey.length ? renderMessage(language, l.messageKey, l.messageArgs) : "";
  j["durationMicros"] = l.durationMicros;
  j["simulated"] = simulated;
  return j;
}

// ── identity and access management ────────────────────────────────────────

Json userRow(const UserAccount u, const string[] scopes, long now) {
  auto j = auditRow(u);
  j["displayName"] = u.displayName;
  j["email"] = u.email;
  j["language"] = u.language;
  j["password"] = Json(null); // write-only
  list(j, "roles", u.roles);
  list(j, "scopes", scopes);
  j["locked"] = u.locked;
  j["temporarilyLocked"] = !u.locked && u.isLockedAt(now);
  j["failedLogins"] = u.failedLogins;
  j["lastLoginAt"] = isoTime(u.lastLoginAt);
  return j;
}

Json roleRow(const Role r, long users) {
  auto j = auditRow(r);
  j["name"] = r.name;
  j["description"] = r.description;
  list(j, "scopes", r.scopes);
  j["builtIn"] = r.builtIn;
  j["userCount"] = users;
  return j;
}

Json logEntryRow(const LogEntry e) {
  auto j = auditRow(e);
  j["category"] = cast(string) e.category;
  j["severity"] = cast(string) e.severity;
  j["eventType"] = e.eventType;
  j["subject"] = e.subject;
  j["actor"] = e.createdBy.value;
  j["message"] = e.message;
  j["details"] = e.details;
  return j;
}

Json statisticsRow(const RspStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!RspStatistics) {
    static if (name == "tenantId")
      j[name] = s.tenantId.value;
    else
      j[name] = __traits(getMember, s, name);
  }
  return j;
}

// ── results ───────────────────────────────────────────────────────────────

Json resultRow(R)(const R r) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!R)
    j[name] = __traits(getMember, r, name);
  return j;
}

///
unittest {
  UserAccount u;
  u.passwordHash = "pbkdf2-sha256$1$x$y";
  u.roles = ["Viewer"];
  auto ur = userRow(u, ["Read"], 0);
  assert(!ur.toString.canFind("pbkdf2") && ur["rolesText"].get!string == "Viewer" && ur["scopes"].length == 1);
  TeamMember m;
  m.userId = "ada";
  m.validTo = validityTime("2026-12-31", "validTo", true);
  auto mr = memberRow(m, "AP", "", validityTime("2026-06-01", "date"));
  assert(mr["validTo"].get!string == "2026-12-31" && mr["valid"].get!bool && mr["validFrom"].type == Json.Type.null_);
  ResponsibilityRule r;
  r.agents = ["ada", "bob"];
  assert(ruleRow(r, "PO", "", 0)["agentsText"].get!string == "ada, bob");
  DeterminationLog l;
  l.agents = ["ada"];
  l.agentDetails = [Agent("ada", "Ada", "", MemberRole.accountable, "approver", "ap").toDetail];
  l.messageKey = "det.found";
  l.messageArgs = ["1", "AP team"];
  auto dr = determinationRow(l, DeterminationNames("PO"), true, "de");
  assert(dr["message"].get!string == "1 Bearbeiter durch Regel 'AP team' ermittelt", dr["message"].get!string);
  assert(dr["agentDetailsText"].get!string == "Ada (ada) · accountable · approver · ap" && dr["simulated"].get!bool);
  assert(agentDetailText("bob") == "bob");
  assert(resultRow(SeedResult(1, 2, 3, 4, 5, 6, 7, 8, 9))["determinations"].get!long == 9);
}
