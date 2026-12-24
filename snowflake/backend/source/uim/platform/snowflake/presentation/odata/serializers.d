/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (counts, rights) are passed in by the engine, which computes them once per
/// request. Password hashes are never part of a row.
module uim.platform.snowflake.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.snowflake;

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

// ── Snowflake accounts ────────────────────────────────────────────────────────────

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
        j[apiName(name)] = isoTime(v); // the only long members of the Snowflake model are times
      else static if (is(M == string[]))
        list(j, name, v);
      else
        j[apiName(name)] = v;
    }}
}

/// The allowed next states (comma separated, for the UI).
private string nextStatusesOf(E)(E status) {
  return nextStates(status).map!(s => cast(string) s).join(",");
}

/// Facts of an account derived from what lives in it.
struct AccountFacts {
  long connectors;
  long warehouses;
  long runningWarehouses;
  long creditsPerHour;
  long databases;
  long shares;
  long snowflakeRoles;
}

Json accountRow(const SnowflakeAccount e, const AccountFacts facts) @trusted {
  auto j = auditRow(e);
  put(j, e);
  j["nextStatuses"] = nextStatusesOf(e.status);
  static foreach (name; FieldNameTuple!AccountFacts)
    j[name] = __traits(getMember, facts, name);
  return j;
}

Json connectorRow(const ZerocopyConnector e, string accountName, long shares) {
  auto j = auditRow(e);
  put(j, e);
  j["nextStatuses"] = nextStatusesOf(e.status);
  j["accountName"] = accountName;
  j["shares"] = shares;
  return j;
}

Json warehouseRow(const SnowflakeWarehouse e, string accountName) {
  auto j = auditRow(e);
  put(j, e);
  j["nextStatuses"] = nextStatusesOf(e.status);
  j["accountName"] = accountName;
  j["creditsPerHour"] = e.credits;
  return j;
}

Json databaseRow(const SnowflakeDatabase e, string accountName) {
  auto j = auditRow(e);
  put(j, e);
  j["nextStatuses"] = nextStatusesOf(e.status);
  j["accountName"] = accountName;
  j["restorableUntil"] = isoTime(e.restorableUntil);
  return j;
}

Json shareRow(const DataProductShare e, string accountName, string connectorName, long now) {
  auto j = auditRow(e);
  put(j, e);
  j["nextStatuses"] = nextStatusesOf(e.status);
  j["accountName"] = accountName;
  j["connectorName"] = textOrNull(connectorName);
  j["stale"] = e.isStale(now);
  return j;
}

Json snowflakeRoleRow(const SnowflakeRole e, string accountName) {
  auto j = auditRow(e);
  put(j, e);
  j["accountName"] = accountName;
  return j;
}

Json requestRow(const ProvisioningRequest e, string resultAccountName) {
  auto j = auditRow(e);
  put(j, e);
  j["nextStatuses"] = nextStatusesOf(e.status);
  j["resultAccountName"] = textOrNull(resultAccountName);
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long accounts;
  long warehouses;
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
  j["maxAccounts"] = e.maxAccounts;
  j["maxWarehouses"] = e.maxWarehouses;
  j["maxUsers"] = e.maxUsers;
  j["accountQuota"] = q.accounts;
  j["warehouseQuota"] = q.warehouses;
  j["userQuota"] = q.users;
  j["accounts"] = usage.accounts;
  j["warehouses"] = usage.warehouses;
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
  j["accountId"] = textOrNull(h.accountId);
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

Json statisticsRow(const SnowflakeStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!SnowflakeStatistics) {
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
  SnowflakeAccount a;
  a.id = SnowflakeAccountId("analytics");
  auto ar = accountRow(a, AccountFacts(1, 3, 2, 12));
  assert(ar["warehouses"].get!long == 3 && ar["creditsPerHour"].get!long == 12 && ar["activatedAt"].type == Json.Type.null_);
  assert(ar["nextStatuses"].get!string == "processing,active,failed");
  SnowflakeWarehouse wh;
  wh.size = WarehouseSize.small;
  wh.status = WarehouseStatus.started;
  auto wr = warehouseRow(wh, "Analytics");
  assert(wr["creditsPerHour"].get!long == 2 && wr["autoSuspend"].get!long == 300 && wr["autoResume"].get!bool);
  DataProductShare s;
  s.status = ShareStatus.active;
  auto sr = shareRow(s, "Analytics", "", plusDays(0, 3));
  assert(sr["stale"].get!bool && sr["connectorName"].type == Json.Type.null_ && sr["connectorId"].type == Json.Type.null_);
  SnowflakeRole sfr;
  sfr.privileges = ["USAGE", "SELECT"];
  assert(snowflakeRoleRow(sfr, "Analytics")["privilegesText"].get!string == "USAGE, SELECT");
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 1, 3));
  assert(tr["accountQuota"].get!long == 2 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
}
