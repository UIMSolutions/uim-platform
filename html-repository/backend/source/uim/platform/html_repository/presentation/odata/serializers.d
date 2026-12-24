/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (counts, rights) are passed in by the engine, which computes them once per
/// request. Password hashes are never part of a row.
module uim.platform.html_repository.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.html_repository;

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

// ── repository ────────────────────────────────────────────────────────────

/// The members of an entity under their API names: enums as text, ids as text
/// or null, times ("…At") as ISO 8601, other numbers as they are. The audit
/// members come from auditRow.
private void put(string[] skip = null, E)(ref Json j, const E e) @trusted {
  static foreach (name; FieldNameTuple!E)
    static if (!["tenantId", "id", "createdBy", "createdAt", "updatedBy", "updatedAt"].canFind(name) && !skip.canFind(name)) {{
      alias M = typeof(__traits(getMember, E.init, name));
      auto v = __traits(getMember, e, name);
      static if (is(M == enum))
        j[apiName(name)] = cast(string) v;
      else static if (is(M == struct))
        j[apiName(name)] = textOrNull(v.value);
      else static if (is(M == long) && name.endsWith("At"))
        j[apiName(name)] = isoTime(v);
      else static if (is(M == string[]))
        list(j, name, v);
      else
        j[apiName(name)] = v;
    }}
}

/// Facts of a host derived from its applications and files.
struct HostFacts {
  long apps;
  long usedBytes;
}

Json hostRow(const AppHost h, const HostFacts facts) {
  auto j = auditRow(h);
  put(j, h);
  j["apps"] = facts.apps;
  j["usedBytes"] = facts.usedBytes;
  j["usagePercent"] = usagePercent(facts.usedBytes, h);
  return j;
}

/// Facts of an application derived from its host, versions, files and routes.
struct AppFacts {
  string hostName;
  long versions;
  string latestVersionCode;
  long storedBytes;
  long routes;
}

Json appRow(const HtmlApp a, const AppFacts facts, string contentRoot) {
  auto j = auditRow(a);
  put(j, a);
  j["appHostName"] = facts.hostName;
  j["versions"] = facts.versions;
  j["latestVersionCode"] = facts.latestVersionCode;
  j["storedBytes"] = facts.storedBytes;
  j["routes"] = facts.routes;
  j["contentPath"] = contentRoot ~ "/" ~ a.name ~ "/";
  return j;
}

/// The allowed next states of a version (comma separated, for the UI).
string nextStatusesOf(VersionStatus s) {
  return domainEnumValues!VersionStatus.filter!(to => canTransition(s, cast(VersionStatus) to)).join(",");
}

Json versionRow(const AppVersion v, string appName) {
  auto j = auditRow(v);
  put(j, v);
  j["nextStatuses"] = nextStatusesOf(v.status);
  j["appName"] = appName;
  j["editable"] = v.isEditable;
  return j;
}

Json fileRow(const AppFile f) {
  auto j = auditRow(f);
  put(j, f);
  j["content"] = Json(null); // write-only (download: /files/{id}/content)
  j["etag"] = f.etag;
  j["name"] = f.name;
  return j;
}

Json routeRow(const AppRoute r, string appName, bool live) {
  auto j = auditRow(r);
  put(j, r);
  j["appName"] = appName;
  j["live"] = live;
  return j;
}

Json deploymentRow(const Deployment d) {
  auto j = auditRow(d);
  put(j, d);
  return j;
}

Json cacheStatsRow(const ContentCacheStats s) {
  return Json(["entries": Json(s.entries), "bytes": Json(s.bytes), "hits": Json(s.hits), "misses": Json(s.misses),
    "hitPercent": Json(s.hitPercent), "capacityBytes": Json(s.capacityBytes)]);
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long appHosts;
  long apps;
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
  j["maxAppHosts"] = e.maxAppHosts;
  j["maxApps"] = e.maxApps;
  j["maxUsers"] = e.maxUsers;
  j["hostQuota"] = q.appHosts;
  j["appQuota"] = q.apps;
  j["userQuota"] = q.users;
  j["appHosts"] = usage.appHosts;
  j["apps"] = usage.apps;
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
  j["appId"] = textOrNull(h.appId);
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

Json statisticsRow(const HtmlRepositoryStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!HtmlRepositoryStatistics) {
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
  AppHost h;
  h.id = AppHostId("prod");
  h.labels = ["prod"];
  h.sizeLimitMb = 1;
  auto hr = hostRow(h, HostFacts(2, 512 * 1024));
  assert(hr["labelsText"].get!string == "prod" && hr["usagePercent"].get!long == 50 && hr["sizeLimitMb"].get!long == 1);
  HtmlApp a;
  a.name = "orders";
  a.deployedAt = 0;
  auto ar = appRow(a, AppFacts("Production", 2, "1.1.0", 10, 1), "/api/v1/html-repository/content");
  assert(ar["contentPath"].get!string == "/api/v1/html-repository/content/orders/" && ar["deployedAt"].type == Json.Type.null_);
  assert(ar["visibility"].get!string == "private" && ar["activeVersionId"].type == Json.Type.null_);
  AppVersion v;
  v.fileCount = 3;
  auto vr = versionRow(v, "orders");
  assert(vr["nextStatuses"].get!string == "active,archived" && vr["fileCount"].get!long == 3 && vr["editable"].get!bool);
  AppFile f;
  f.path = "css/a.css";
  f.size = 12;
  auto fr = fileRow(f);
  assert(fr["size"].get!long == 12 && fr["name"].get!string == "a.css" && fr["content"].type == Json.Type.null_);
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(1, 2, 3));
  assert(tr["appQuota"].get!long == 5 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
}
