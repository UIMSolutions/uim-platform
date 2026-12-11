/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names of referenced resources, counts, totals) are passed in by the
/// engine, which computes them once per request. Password hashes are never
/// part of a row.
module uim.platform.customer_identity.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.customer_identity;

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

// ── content ───────────────────────────────────────────────────────────────

Json catalogRow(const Catalog c, long commands) {
  auto j = auditRow(c);
  j["name"] = c.name;
  j["description"] = c.description;
  j["version"] = c.version_;
  list(j, "labels", c.labels);
  j["builtIn"] = c.builtIn;
  j["commandCount"] = commands;
  return j;
}

/// What a command row shows of its catalog and executions.
struct CommandFacts {
  string catalogName;
  long executions;
  Execution last;
}

Json commandRow(const Command c, const CommandFacts f) {
  auto j = auditRow(c);
  j["catalogId"] = c.catalogId;
  j["catalogName"] = textOrNull(f.catalogName);
  j["name"] = c.name;
  j["description"] = c.description;
  j["version"] = c.version_;
  j["parameters"] = c.parameters;
  j["steps"] = c.steps;
  j["outputs"] = c.outputs;
  j["timeoutSeconds"] = c.timeoutSeconds;
  list(j, "labels", c.labels);
  j["deprecated"] = c.deprecated_;
  j["builtIn"] = c.builtIn;
  CommandDefinition d;
  try
    d = c.definition;
  catch (CustomerIdentityException) {
  }
  j["parametersText"] = d.parameters.map!(p => p.key ~ (p.required ? "*" : "")).join(", ");
  j["stepsText"] = d.steps.map!(s => s.name).join(" → ");
  j["stepCount"] = d.steps.length;
  j["hasApproval"] = d.hasApproval;
  j["executionCount"] = f.executions;
  j["lastExecutionId"] = textOrNull(f.last.id.value);
  j["lastExecutionStatus"] = f.last.isNull ? Json(null) : Json(cast(string) f.last.status);
  j["lastExecutionAt"] = isoTime(f.last.startedAt);
  return j;
}

Json inputSetRow(const InputSet s, string commandName) {
  auto j = auditRow(s);
  j["name"] = s.name;
  j["description"] = s.description;
  j["commandId"] = s.commandId;
  j["commandName"] = textOrNull(commandName);
  list(j, "values", s.maskedValues, "\n");
  list(j, "sensitiveKeys", s.sensitiveKeys);
  return j;
}

// ── operation ─────────────────────────────────────────────────────────────

Json executionRow(const Execution e, string commandName, long now) {
  auto j = auditRow(e);
  j["commandId"] = e.commandId.value;
  j["commandName"] = textOrNull(commandName.length ? commandName : e.commandName);
  j["catalogId"] = textOrNull(e.catalogId);
  j["commandVersion"] = e.commandVersion;
  j["status"] = cast(string) e.status;
  j["trigger"] = cast(string) e.trigger;
  list(j, "input", e.input, "\n");
  list(j, "outputs", e.outputs, "\n");
  j["stepRuns"] = e.stepRuns;
  j["currentStep"] = e.currentStep;
  j["waitingStep"] = textOrNull(e.waitingStep);
  j["progress"] = e.progressPercent;
  j["message"] = textOrNull(e.message);
  j["startedAt"] = isoTime(e.startedAt);
  j["finishedAt"] = isoTime(e.finishedAt);
  j["deadline"] = isoTime(e.deadline);
  j["durationMs"] = e.durationMsAt(now);
  j["startedBy"] = e.createdBy.value;
  j["inputSetId"] = textOrNull(e.inputSetId);
  j["scheduleId"] = textOrNull(e.scheduleId);
  j["triggerId"] = textOrNull(e.triggerId);
  j["retryOf"] = textOrNull(e.retryOf);
  j["note"] = textOrNull(e.note);
  return j;
}

Json scheduleRow(const Schedule s, string commandName) {
  auto j = auditRow(s);
  j["name"] = s.name;
  j["description"] = s.description;
  j["commandId"] = s.commandId;
  j["commandName"] = textOrNull(commandName);
  j["inputSetId"] = textOrNull(s.inputSetId);
  list(j, "input", s.input, "\n");
  j["kind"] = cast(string) s.kind;
  j["cron"] = textOrNull(s.kind == ScheduleKind.recurring ? s.cron : "");
  j["runAt"] = s.runAt > 0 ? Json(isoTimeText(s.runAt)) : Json(null);
  j["status"] = cast(string) s.status;
  j["nextRunAt"] = isoTime(s.isActive ? s.nextRunAt : 0);
  j["lastRunAt"] = isoTime(s.lastRunAt);
  j["lastExecutionId"] = textOrNull(s.lastExecutionId);
  j["lastStatus"] = textOrNull(s.lastStatus);
  j["runs"] = s.runs;
  return j;
}

Json triggerRow(const Trigger t, string commandName) {
  auto j = auditRow(t);
  j["name"] = t.name;
  j["description"] = t.description;
  j["eventType"] = t.eventType;
  j["source"] = textOrNull(t.source);
  j["condition"] = textOrNull(t.condition);
  j["commandId"] = t.commandId;
  j["commandName"] = textOrNull(commandName);
  j["inputSetId"] = textOrNull(t.inputSetId);
  list(j, "inputMapping", t.inputMapping, "\n");
  j["active"] = t.active;
  j["fired"] = t.fired;
  j["lastFiredAt"] = isoTime(t.lastFiredAt);
  j["lastExecutionId"] = textOrNull(t.lastExecutionId);
  return j;
}

/// secret: the plain secret right after its creation ("" otherwise).
Json accountRow(const ServiceAccount a, long now, string secret = "") {
  auto j = auditRow(a);
  j["name"] = a.name;
  j["description"] = a.description;
  list(j, "scopes", a.scopes);
  j["status"] = cast(string) a.status;
  j["expiresAt"] = a.expiresAt > 0 ? Json(validityText(a.expiresAt, true)) : Json(null);
  j["secretHint"] = a.secretHint.length ? Json("…" ~ a.secretHint) : Json(null);
  j["secretCreatedAt"] = isoTime(a.secretCreatedAt);
  j["lastUsedAt"] = isoTime(a.lastUsedAt);
  j["usable"] = a.isUsableAt(now);
  j["secret"] = textOrNull(secret);
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long commands;
  long executions;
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
  j["maxCommands"] = e.maxCommands;
  j["maxExecutionsPerDay"] = e.maxExecutionsPerDay;
  j["maxSchedules"] = e.maxSchedules;
  j["commandQuota"] = q.commands;
  j["executionQuota"] = q.executionsPerDay;
  j["scheduleQuota"] = q.schedules;
  j["commands"] = usage.commands;
  j["executions"] = usage.executions;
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
  j["parentId"] = textOrNull(n.parentId);
  return j;
}

Json searchHitRow(const SearchHit h) {
  auto j = Json.emptyObject;
  j["type"] = h.type;
  j["id"] = h.id;
  j["title"] = h.title;
  j["description"] = h.description;
  j["parentId"] = textOrNull(h.parentId);
  j["score"] = h.score;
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

Json statisticsRow(const CidStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!CidStatistics) {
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
  Command c;
  c.name = "Restart";
  c.parameters = `[{"key":"app","required":true}]`;
  c.steps = `[{"name":"stop","kind":"echo"},{"name":"ok","kind":"approval"}]`;
  Execution last;
  last.id = ExecutionId("e1");
  last.status = ExecutionStatus.failed;
  auto cr = commandRow(c, CommandFacts("Ops", 3, last));
  assert(cr["lastExecutionStatus"].get!string == "failed" && cr["stepsText"].get!string == "stop → ok");
  assert(cr["hasApproval"].get!bool && cr["parametersText"].get!string == "app*" && cr["executionCount"].get!long == 3);
  Execution x;
  x.startedAt = 10_000_000;
  x.finishedAt = 40_000_000;
  x.input = ["app=shop", "token=" ~ maskedValue];
  x.status = ExecutionStatus.succeeded;
  auto xr = executionRow(x, "Restart", 0);
  assert(xr["durationMs"].get!long == 3000 && xr["progress"].get!long == 100 && xr["input"].length == 2);
  InputSet s;
  s.values = ["token=geheim"];
  s.sensitiveKeys = ["token"];
  assert(!inputSetRow(s, "")["valuesText"].get!string.canFind("geheim"));
  ServiceAccount a;
  a.secretHash = "pbkdf2$secret";
  a.secretHint = "abcd";
  auto ar = accountRow(a, 0, "the-secret");
  assert(!ar.toString.canFind("pbkdf2") && ar["secretHint"].get!string == "…abcd" && ar["secret"].get!string == "the-secret");
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 1, 3));
  assert(tr["commandQuota"].get!long == 10 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
  assert(resultJson(SeedResult(1, 2, 3, 4))["executions"].get!long == 4);
}
