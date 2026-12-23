/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (counts) are passed in by the engine, which computes them once per
/// request. Password hashes are never part of a row; the problems of
/// connection checks are rendered in the caller's language.
module uim.platform.analytics.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.analytics;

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

// ── analytics ────────────────────────────────────────────────────────────

/// An entity (connection, asset): all its attributes under their API names (times
/// as ISO 8601, empty references null, lists also as text).
Json entityRow(E)(const E e) @trusted {
  auto j = auditRow(e);
  static foreach (name; FieldNameTuple!E) {
    static if (!["id", "tenantId", "createdAt", "createdBy", "updatedAt", "updatedBy"].canFind(name)) {
      {
        alias M = typeof(__traits(getMember, E, name));
        enum api = apiName(name);
        auto v = __traits(getMember, e, name);
        static if (is(M == enum))
          j[api] = cast(string) v;
        else static if (is(M == struct))
          j[api] = textOrNull(v.value);
        else static if (is(M == string[]))
          list(j, api, v);
        else static if (is(M == long) && api.endsWith("At"))
          j[api] = isoTime(v);
        else
          j[api] = v;
      }
    }
  }
  return j;
}

private Json nameOf(const string[string] names, string id) {
  if (id.length == 0)
    return Json(null);
  auto name = id in names;
  return Json(name is null ? id : *name);
}

Json connectionRow(const DataConnection c, long assets, string language) {
  auto j = entityRow(c);
  j["lastError"] = c.lastError.length ? Json(decodeMessage(language, c.lastError)) : Json(null);
  j["assets"] = assets;
  return j;
}

/// connections: names by connection id.
Json assetRow(const InsightAsset a, const string[string] connections) {
  auto j = entityRow(a);
  j["connectionName"] = nameOf(connections, a.connectionId.value);
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long connections;
  long assets;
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
  j["maxConnections"] = e.maxConnections;
  j["maxAssets"] = e.maxAssets;
  j["maxUsers"] = e.maxUsers;
  j["connectionQuota"] = q.connections;
  j["assetQuota"] = q.assets;
  j["userQuota"] = q.users;
  j["connections"] = usage.connections;
  j["assets"] = usage.assets;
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

Json statisticsRow(const AnalyticsStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!AnalyticsStatistics) {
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
  InsightAsset a;
  a.name = "Revenue";
  a.connectionId = ConnectionId("c");
  a.measures = ["revenue", "margin"];
  auto ar = assetRow(a, ["c": "HANA"]);
  assert(ar["connectionName"].get!string == "HANA" && ar["measuresText"].get!string == "revenue, margin");
  assert(ar["kind"].get!string == "story" && ar["publishedAt"].type == Json.Type.null_ && ar["version"].get!long == 0);
  assert(assetRow(InsightAsset.init, null)["connectionName"].type == Json.Type.null_);
  DataConnection c;
  c.lastError = encodeMessage("check.noAddress", "HANA");
  auto cr = connectionRow(c, 2, "de");
  assert(cr["lastError"].get!string == "Die Verbindung 'HANA' hat keine Adresse" && cr["assets"].get!long == 2);
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(1, 2, 3));
  assert(tr["assetQuota"].get!long == 50 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
}
