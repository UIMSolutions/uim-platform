/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (counts) are passed in by the engine, which computes them once per
/// request. Password hashes are never part of a row; diagnostics are
/// rendered in the caller's language.
module uim.platform.abap_compiler.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.abap_compiler;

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

// ── ABAP development ──────────────────────────────────────────────────────

Json programRow(const AbapProgram p) {
  auto j = auditRow(p);
  j["name"] = p.name;
  j["title"] = p.title;
  j["programType"] = cast(string) p.programType;
  j["language"] = p.language;
  j["packageName"] = p.packageName;
  j["sourceCode"] = p.sourceCode;
  j["sourceLines"] = p.sourceLines;
  j["compileState"] = cast(string) p.compileState;
  j["lastJobId"] = textOrNull(p.lastJobId);
  j["lastCompiledAt"] = isoTime(p.lastCompiledAt);
  j["errors"] = p.errors;
  j["warnings"] = p.warnings;
  j["compilations"] = p.compilations;
  return j;
}

/// The diagnostics of a job in a language (array of objects).
Json diagnosticsJson(const Diagnostic[] diagnostics, string language) {
  auto a = Json.emptyArray;
  foreach (d; diagnostics)
    a ~= d.toJson(language);
  return a;
}

/// A job; diagnostics as JSON text and the IR as one text (OData strings).
Json jobRow(const CompilationJob job, string language) @trusted {
  auto j = auditRow(job);
  j["programId"] = textOrNull(job.programId.value);
  j["programName"] = textOrNull(job.programName);
  j["programType"] = cast(string) job.programType;
  j["status"] = cast(string) job.status;
  j["checkOnly"] = job.checkOnly;
  j["adHoc"] = job.isAdHoc;
  j["tokens"] = job.tokens;
  j["statements"] = job.statements;
  j["sourceLines"] = job.sourceLines;
  j["errors"] = job.errors;
  j["warnings"] = job.warnings;
  j["infos"] = countOf(job.diagnostics, DiagnosticSeverity.info);
  j["durationMicros"] = job.durationMicros;
  j["startedAt"] = isoTime(job.startedAt);
  j["finishedAt"] = isoTime(job.finishedAt);
  j["diagnostics"] = diagnosticsJson(job.diagnostics, language).toString;
  j["generatedCode"] = job.generatedCode.join("\n");
  j["sourceCode"] = textOrNull(job.sourceCode);
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long programs;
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
  j["maxPrograms"] = e.maxPrograms;
  j["maxCompilationsPerDay"] = e.maxCompilationsPerDay;
  j["maxUsers"] = e.maxUsers;
  j["programQuota"] = q.programs;
  j["compilationQuota"] = q.compilationsPerDay;
  j["userQuota"] = q.users;
  j["programs"] = usage.programs;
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

Json statisticsRow(const AbapStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!AbapStatistics) {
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
  AbapProgram p;
  p.name = "ZHELLO";
  p.sourceCode = "REPORT zhello.\n";
  assert(programRow(p)["sourceLines"].get!long == 1 && programRow(p)["lastJobId"].type == Json.Type.null_);
  CompilationJob job;
  job.diagnostics = [Diagnostic.of(DiagnosticSeverity.error, "S001", 2, 1, "ENDIF", "IF")];
  auto de = jobRow(job, "de");
  assert(de["adHoc"].get!bool && parseJsonString(de["diagnostics"].get!string)[0]["message"].get!string.canFind("ohne"));
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 3));
  assert(tr["programQuota"].get!long == 25 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
}
