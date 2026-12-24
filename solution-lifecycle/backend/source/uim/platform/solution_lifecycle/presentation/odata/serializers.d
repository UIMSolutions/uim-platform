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

// ── solution lifecycle ───────────────────────────────────────────────────────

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
        j[apiName(name)] = isoTime(v); // the long members are times; others are skipped and set
      else static if (is(M == string[]))
        list(j, name, v);
      else
        j[apiName(name)] = v;
    }}
}

/// The modules as JSON text (name, moduleType, state, urls, …).
string modulesText(const MtaModule[] modules) {
  auto a = Json.emptyArray;
  foreach (m; modules)
    a ~= m.toRecord();
  return a.toString;
}

Json archiveRow(const MtaArchive e, long solutions) {
  auto j = auditRow(e);
  put!(["modules", "fileSizeBytes"])(j, e);
  j["fileSizeBytes"] = e.fileSizeBytes;
  j["modules"] = modulesText(e.modules);
  j["moduleCount"] = e.modules.length;
  j["solutions"] = solutions;
  return j;
}

/// newer: the archive that would update the solution (MtaArchive.init = none).
Json solutionRow(const Mta e, const MtaArchive newer, long subscribers) {
  auto j = auditRow(e);
  put!(["modules"])(j, e);
  j["modules"] = modulesText(e.modules);
  j["moduleCount"] = e.modules.length;
  j["busy"] = e.isBusy;
  j["updateArchiveId"] = textOrNull(newer.id.value);
  j["updateVersion"] = textOrNull(newer.mtaVersion);
  j["subscribers"] = subscribers;
  return j;
}

Json operationRow(const MtaOperation e, long now) {
  auto j = auditRow(e);
  put!(["previousStatus", "logLines"])(j, e);
  j["logText"] = e.logLines.join("\n");
  j["active"] = e.isActive;
  j["durationSeconds"] = e.durationSeconds(now);
  return j;
}

Json subscriptionRow(const MtaSubscription e) {
  auto j = auditRow(e);
  put(j, e);
  j["busy"] = e.isBusy;
  return j;
}

/// What other tenants see of a provided solution: no archive, modules or people.
Json providedSolutionRow(const Mta e, bool subscribed) {
  auto j = Json.emptyObject;
  j["id"] = e.tenantId.value ~ "~" ~ e.id.value;
  j["mtaId"] = e.mtaId;
  j["mtaVersion"] = e.mtaVersion;
  j["description"] = e.description;
  j["providerTenantId"] = e.tenantId.value;
  j["providerSpaceId"] = e.spaceId;
  j["subscribed"] = subscribed;
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long solutions;
  long subscriptions;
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
  j["solutionQuota"] = q.solutions;
  j["subscriptionQuota"] = q.subscriptions;
  j["userQuota"] = q.users;
  j["solutions"] = usage.solutions;
  j["subscriptions"] = usage.subscriptions;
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
  MtaArchive a;
  a.id = MtaArchiveId("a1");
  a.targetPlatforms = ["CF", "KYMA"];
  a.fileSizeBytes = 7;
  MtaModule m;
  m.name = "srv";
  a.modules = [m];
  auto ar = archiveRow(a, 2);
  assert(ar["targetPlatformsText"].get!string == "CF, KYMA" && ar["fileSizeBytes"].get!long == 7 && ar["solutions"].get!long == 2);
  assert(ar["moduleCount"].get!long == 1 && parseJsonString(ar["modules"].get!string)[0]["name"].get!string == "srv");
  auto sr = solutionRow(Mta.init, MtaArchive.init, 0);
  assert(sr["updateVersion"].type == Json.Type.null_ && sr["busy"].get!bool && sr["deployedAt"].type == Json.Type.null_);
  MtaOperation o;
  o.logLines = ["a", "b"];
  o.startedAt = 5;
  auto or = operationRow(o, 5 + 3 * hnsecsPerSecondL);
  assert(or["logText"].get!string == "a\nb" && or["active"].get!bool && or["durationSeconds"].get!long == 3 && "previousStatus" !in or);
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 1, 3));
  assert(tr["solutionQuota"].get!long == 5 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
}
