/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (counts, rights) are passed in by the engine, which computes them once per
/// request. Password hashes are never part of a row.
module uim.platform.postgres.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.postgres;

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

// ── PostgreSQL instances and what belongs to them ─────────────────────────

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
        j[apiName(name)] = isoTime(v); // the only long members of these entities are times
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

/// Facts of an instance derived from what belongs to it.
struct InstanceFacts {
  string planName;
  long bindings; /// without the ended ones
  long databaseUsers;
  long extensions;
  bool backupEnabled;
}

Json planRow(const ServicePlan e, long instances) {
  auto j = auditRow(e);
  put(j, e);
  j["instances"] = instances;
  return j;
}

Json instanceRow(const ServiceInstance e, const InstanceFacts facts) @trusted {
  auto j = auditRow(e);
  put(j, e);
  j["nextStatuses"] = nextStatusesOf(e.status);
  static foreach (name; FieldNameTuple!InstanceFacts)
    j[name] = __traits(getMember, facts, name);
  return j;
}

/// The row of something in an instance: its members, next states and the name of the instance.
Json childRow(E)(const E e, string instanceName) {
  auto j = auditRow(e);
  put(j, e);
  static if (is(typeof(nextStates(e.status))))
    j["nextStatuses"] = nextStatusesOf(e.status);
  j["instanceName"] = instanceName;
  return j;
}

/// The binding with the endpoint of its instance; the URI has no password.
Json bindingRow(const ServiceBinding e, const ServiceInstance instance, long now) {
  auto j = childRow(e, instance.name);
  j["host"] = textOrNull(instance.host);
  j["port"] = instance.port;
  j["dbName"] = instance.dbName;
  j["uri"] = instance.host.length ? Json("postgresql://" ~ e.username ~ "@" ~ instance.host ~ ":" ~ instance.port.to!string
      ~ "/" ~ instance.dbName ~ "?sslmode=" ~ cast(string) e.sslMode) : Json(null);
  j["expiring"] = e.isExpiring(now);
  return j;
}

Json backupPolicyRow(const BackupPolicy e, string instanceName, long now) {
  auto j = childRow(e, instanceName);
  j["overdue"] = e.isOverdue(now);
  return j;
}

Json maintenanceWindowRow(const MaintenanceWindow e, string instanceName, long now) {
  auto j = childRow(e, instanceName);
  j["upcoming"] = e.isUpcoming(now);
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long instances;
  long bindings;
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
  j["maxInstances"] = e.maxInstances;
  j["maxBindings"] = e.maxBindings;
  j["maxUsers"] = e.maxUsers;
  j["instanceQuota"] = q.instances;
  j["bindingQuota"] = q.bindings;
  j["userQuota"] = q.users;
  j["instances"] = usage.instances;
  j["bindings"] = usage.bindings;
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
  j["instanceId"] = textOrNull(h.instanceId);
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

Json statisticsRow(const PostgresStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!PostgresStatistics) {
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
  ServiceInstance i;
  i.id = ServiceInstanceId("orders");
  i.name = "Orders";
  auto ir = instanceRow(i, InstanceFacts("Premium", 3, 2, 1, true));
  assert(ir["bindings"].get!long == 3 && ir["backupEnabled"].get!bool && ir["provisionedAt"].type == Json.Type.null_);
  assert(ir["nextStatuses"].get!string == "active,failed" && ir["engineVersion"].get!string == "16");
  ServiceBinding b;
  b.username = "app_1";
  assert(bindingRow(b, i, 0)["uri"].type == Json.Type.null_, "no endpoint yet");
  i.host = "db.example.com";
  auto br = bindingRow(b, i, 0);
  assert(br["uri"].get!string == "postgresql://app_1@db.example.com:5432/postgres?sslmode=require" && !br["expiring"].get!bool);
  DatabaseUser du;
  du.roles = ["readonly", "readwrite"];
  assert(childRow(du, "Orders")["rolesText"].get!string == "readonly, readwrite");
  DatabaseExtension x;
  assert(childRow(x, "Orders")["schema"].get!string == "public");
  assert("nextStatuses" !in childRow(Configuration.init, "Orders"));
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 1, 3));
  assert(tr["instanceQuota"].get!long == 2 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
}
