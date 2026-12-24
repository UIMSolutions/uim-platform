/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (counts, rights) are passed in by the engine, which computes them once per
/// request. Password hashes are never part of a row.
module uim.platform.solution_lifecycle.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.solution_lifecycle;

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
  j["createdAt"] = isoTime(e.createdAt.toStdTime);
  j["createdBy"] = e.createdBy.value;
  j["updatedAt"] = isoTime(e.updatedAt.toStdTime);
  j["updatedBy"] = e.updatedBy.value;
  return j;
}

private void list(ref Json j, string name, const string[] values, string separator = ", ") {
  j[name] = texts(values);
  j[name ~ "Text"] = values.join(separator);
}

// ── automation ────────────────────────────────────────────────────────────

/// The members of an entity under their API names: enums as text, ids as text
/// or null, optional texts as they are. The audit members come from auditRow.
private void put(string[] skip = null, E)(ref Json j, const E e) @trusted {
  static foreach (name; FieldNameTuple!E)
    static if (!["tenantId", "id", "createdBy", "createdAt", "updatedBy", "updatedAt"].canFind(name) && !skip.canFind(name)) {{
      alias M = typeof(__traits(getMember, E.init, name));
      auto v = __traits(getMember, e, name);
      static if (is(M == enum))
        j[apiName(name)] = cast(string) v;
      else static if (is(M == struct))
        j[apiName(name)] = textOrNull(v.value);
      else static if (is(M == long))
        j[apiName(name)] = isoTime(v); // the only long members of the automation model are times
      else static if (is(M == string[]))
        list(j, name, v);
      else
        j[apiName(name)] = v;
    }}
}

/// Facts of a template derived from its situations and rules.
struct TemplateFacts {
  long situations;
  long openSituations;
  long rules;
  long resolved;
  long autoResolved;
}

Json templateRow(const SituationTemplate e, const TemplateFacts facts) {
  auto j = auditRow(e);
  put(j, e);
  j["situations"] = facts.situations;
  j["openSituations"] = facts.openSituations;
  j["rules"] = facts.rules;
  j["automationPercent"] = facts.resolved > 0 ? facts.autoResolved * 100 / facts.resolved : 0;
  return j;
}

/// The allowed next states of a situation (comma separated, for the UI).
string nextStatusesOf(SituationStatus s) {
  return domainEnumValues!SituationStatus.filter!(to => canTransition(s, cast(SituationStatus) to)).join(",");
}

/// Names of the referenced template, action and rule of a situation.
struct SituationNames {
  string template_;
  string action;
  string rule;
}

Json situationRow(const Situation e, const SituationNames names, long now) {
  auto j = auditRow(e);
  put(j, e);
  j["overdue"] = e.isOverdue(now);
  j["nextStatuses"] = nextStatusesOf(e.status);
  j["situationTemplateName"] = names.template_;
  j["actionName"] = textOrNull(names.action);
  j["ruleName"] = textOrNull(names.rule);
  return j;
}

Json actionRow(const SituationAction e, long rules, long executions) {
  auto j = auditRow(e);
  put(j, e);
  j["rules"] = rules;
  j["executions"] = executions;
  return j;
}

/// "delayDays lessOrEqual 2" in a readable form: "delayDays <= 2".
string conditionText(const AutomationRule r) {
  final switch (r.conditionOperator) {
  case ConditionOperator.always:
    return "*";
  case ConditionOperator.isEmpty:
    return r.conditionField ~ " = ∅";
  case ConditionOperator.isNotEmpty:
    return r.conditionField ~ " ≠ ∅";
  case ConditionOperator.equals:
    return r.conditionField ~ " = " ~ r.conditionValue;
  case ConditionOperator.notEquals:
    return r.conditionField ~ " ≠ " ~ r.conditionValue;
  case ConditionOperator.contains:
    return r.conditionField ~ " ∋ " ~ r.conditionValue;
  case ConditionOperator.startsWith:
    return r.conditionField ~ " ^= " ~ r.conditionValue;
  case ConditionOperator.greaterThan:
    return r.conditionField ~ " > " ~ r.conditionValue;
  case ConditionOperator.lessThan:
    return r.conditionField ~ " < " ~ r.conditionValue;
  case ConditionOperator.greaterOrEqual:
    return r.conditionField ~ " ≥ " ~ r.conditionValue;
  case ConditionOperator.lessOrEqual:
    return r.conditionField ~ " ≤ " ~ r.conditionValue;
  }
}

Json ruleRow(const AutomationRule e, string templateName, string actionName) {
  auto j = auditRow(e);
  put(j, e);
  j["condition"] = conditionText(e);
  j["situationTemplateName"] = templateName;
  j["actionName"] = actionName;
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long templates;
  long users;
}

Json tenantRow(const TenantEntry e, const TenantUsage usage) {
  auto j = auditRow(e);
  auto q = e.quota;
  j["name"] = e.name;
  j["description"] = e.description;
  j["plan"] = cast(string) e.plan;
  j["status"] = cast(string) e.status;
  j["adminUser"] = e.adminUser;
  j["adminPassword"] = Json(null); // write-only
  j["contactEmail"] = textOrNull(e.contactEmail);
  j["maxSolutions"] = e.maxSolutions;
  j["maxSubscriptions"] = e.maxSubscriptions;
  j["maxUsers"] = e.maxUsers;
  j["solutionQuota"] = q.templates;
  j["subscriptionQuota"] = q.rules;
  j["userQuota"] = q.users;
  j["templates"] = usage.templates;
  j["users"] = usage.users;
  return j;
}

Json notificationRow(const Notification n) {
  auto j = Json.emptyObject;
  j["id"] = n.id;
  j["kind"] = n.kind;
  j["priority"] = cast(string) n.priority;
  j["title"] = n.title;
  j["description"] = n.description;
  j["createdAt"] = isoTime(n.createdAt);
  j["targetType"] = textOrNull(n.targetType);
  j["targetId"] = textOrNull(n.targetId);
  return j;
}

Json searchHitRow(const SearchHit h) {
  auto j = Json.emptyObject;
  j["type"] = h.type;
  j["id"] = h.id;
  j["title"] = h.title;
  j["description"] = h.description;
  j["score"] = h.score;
  j["situationTemplateId"] = textOrNull(h.situationTemplateId);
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

Json statisticsRow(const SolutionLifecycleStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!SolutionLifecycleStatistics) {
    static if (name == "tenantId")
      j[name] = s.tenantId.value;
    else
      j[name] = __traits(getMember, s, name);
  }
  return j;
}

///
unittest {
  UserAccount u;
  u.passwordHash = "pbkdf2-sha256$1$x$y";
  u.roles = ["Viewer"];
  auto ur = userRow(u, ["Read"], 0);
  assert(!ur.toString.canFind("pbkdf2") && ur["rolesText"].get!string == "Viewer" && ur["scopes"].length == 1);
  SituationTemplate tpl;
  tpl.id = SituationTemplateId("late");
  tpl.labels = ["prod"];
  auto tr0 = templateRow(tpl, TemplateFacts(4, 1, 2, 3, 2));
  assert(tr0["labelsText"].get!string == "prod" && tr0["automationPercent"].get!long == 66 && tr0["resolutionHours"].get!long == 24);
  Situation x;
  x.dueAt = 5;
  auto sr = situationRow(x, SituationNames("Late", "", ""), 10);
  assert(sr["overdue"].get!bool && sr["nextStatuses"].get!string == "inProgress,escalated,resolved,dismissed");
  assert(sr["resolvedAt"].type == Json.Type.null_ && sr["actionName"].type == Json.Type.null_ && sr["dueAt"].type == Json.Type.string);
  AutomationRule r;
  r.conditionField = "delayDays";
  r.conditionOperator = ConditionOperator.lessOrEqual;
  r.conditionValue = "2";
  auto rr = ruleRow(r, "Late", "Shift");
  assert(rr["condition"].get!string == "delayDays ≤ 2" && rr["priority"].get!long == 100 && rr["autoResolve"].type == Json.Type.bool_);
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 3));
  assert(tr["solutionQuota"].get!long == 3 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
}
