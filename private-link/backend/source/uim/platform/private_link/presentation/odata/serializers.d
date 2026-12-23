/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (counts, rights) are passed in by the engine, which computes them once per
/// request. Password hashes are never part of a row.
module uim.platform.private_link.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.private_link;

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

// ── connectivity ──────────────────────────────────────────────────────────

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
        j[apiName(name)] = isoTime(v); // the only long members of the connectivity model are times
      else static if (is(M == string[]))
        list(j, name, v);
      else
        j[apiName(name)] = v;
    }}
}

/// Facts of an instance derived from its endpoints and bindings.
struct InstanceFacts {
  PrivateEndpoint current; /// the endpoint bindings use (or the newest)
  long endpoints;
  long activeBindings;
}

Json instanceRow(const ServiceInstance i, const InstanceFacts facts) {
  auto j = auditRow(i);
  put(j, i);
  auto ready = !i.suspended && facts.current.isReady;
  j["hostname"] = textOrNull(ready ? facts.current.hostname : "");
  j["privateIpAddress"] = textOrNull(ready ? facts.current.privateIpAddress : "");
  j["port"] = ready ? facts.current.port : 0;
  j["endpoints"] = facts.endpoints;
  j["activeBindings"] = facts.activeBindings;
  return j;
}

/// The allowed next states of an endpoint (comma separated, for the UI).
string nextStatusesOf(EndpointStatus s) {
  return domainEnumValues!EndpointStatus.filter!(to => canTransition(s, cast(EndpointStatus) to)).join(",");
}

Json endpointRow(const PrivateEndpoint e, string instanceName, long activeBindings) {
  auto j = auditRow(e);
  put(j, e);
  j["nextStatuses"] = nextStatusesOf(e.status);
  j["activeBindings"] = activeBindings;
  j["serviceInstanceName"] = instanceName;
  return j;
}

Json bindingRow(const ServiceBinding b, string instanceName) {
  auto j = auditRow(b);
  put(j, b);
  j["credentials"] = b.isActive ? b.credentials.toString : "";
  j["serviceInstanceName"] = instanceName;
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long instances;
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
  j["serviceInstanceId"] = textOrNull(h.serviceInstanceId);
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

Json statisticsRow(const PrivateLinkStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!PrivateLinkStatistics) {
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
  i.id = ServiceInstanceId("sql");
  i.labels = ["prod"];
  PrivateEndpoint ready;
  ready.status = EndpointStatus.ready;
  ready.hostname = "db.privatelink.example.com";
  ready.port = 1433;
  auto ir = instanceRow(i, InstanceFacts(ready, 1, 2));
  assert(ir["labelsText"].get!string == "prod" && ir["port"].get!long == 1433 && ir["activeBindings"].get!long == 2);
  i.suspended = true;
  assert(instanceRow(i, InstanceFacts(ready, 1, 2))["hostname"].type == Json.Type.null_, "suspended: not resolvable");
  PrivateEndpoint p;
  auto pr = endpointRow(p, "Orders DB", 0);
  assert(pr["nextStatuses"].get!string == "approved,rejected,failed" && pr["approvedAt"].type == Json.Type.null_);
  ServiceBinding b;
  b.port = 1433;
  assert(parseJsonString(bindingRow(b, "x")["credentials"].get!string)["port"].get!long == 1433);
  b.status = BindingStatus.revoked;
  assert(bindingRow(b, "x")["credentials"].get!string == "", "revoked bindings hand out nothing");
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 3));
  assert(tr["instanceQuota"].get!long == 3 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
}
