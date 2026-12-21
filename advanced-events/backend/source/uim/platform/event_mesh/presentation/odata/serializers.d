/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (counts) are passed in by the engine, which computes them once per
/// request. Password hashes are never part of a row; the status reasons
/// of messages are rendered in the caller's language.
module uim.platform.event_mesh.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.event_mesh;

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

// ── event mesh ────────────────────────────────────────────────────────────

/// An entity of the mesh: all its attributes under their API names (times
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

/// The names of the resources a request refers to, by id.
struct MeshNames {
  string[string] brokers;
  string[string] queues;
  string[string] topics;
  string[string] subscriptions;
  string[string] schemas;
  string[string] applications;
}

private Json nameOf(const string[string] names, string id) {
  if (id.length == 0)
    return Json(null);
  auto name = id in names;
  return Json(name is null ? id : *name);
}

Json queueRow(const EventQueue q, const MeshNames names, QueueLoad load, long subscriptions) {
  auto j = entityRow(q);
  j["brokerName"] = nameOf(names.brokers, q.brokerServiceId.value);
  j["deadMessageQueueName"] = nameOf(names.queues, q.deadMessageQueue.value);
  j["openMessages"] = load.depth;
  j["spoolPercent"] = q.spoolBytes > 0 ? load.bytes * 100 / q.spoolBytes : 0;
  j["subscriptions"] = subscriptions;
  return j;
}

Json topicRow(const Topic t, const MeshNames names, long subscriptions) {
  auto j = entityRow(t);
  j["brokerName"] = nameOf(names.brokers, t.brokerServiceId.value);
  j["schemaName"] = nameOf(names.schemas, t.schemaId.value);
  j["subscriptions"] = subscriptions;
  return j;
}

Json subscriptionRow(const EventSubscription s, const MeshNames names) {
  auto j = entityRow(s);
  j["brokerName"] = nameOf(names.brokers, s.brokerServiceId.value);
  j["topicName"] = nameOf(names.topics, s.topicId.value);
  j["queueName"] = nameOf(names.queues, s.queueId.value);
  j["applicationName"] = nameOf(names.applications, s.applicationId.value);
  return j;
}

Json messageRow(const EventMessage m, const MeshNames names, string language) {
  auto j = entityRow(m);
  j["statusReason"] = m.statusReason.length ? Json(decodeMessage(language, m.statusReason)) : Json(null);
  j["brokerName"] = nameOf(names.brokers, m.brokerServiceId.value);
  j["queueName"] = nameOf(names.queues, m.queueId.value);
  j["subscriptionName"] = nameOf(names.subscriptions, m.subscriptionId.value);
  j["publisherName"] = nameOf(names.applications, m.publisherId.value);
  return j;
}

Json applicationRow(const EventApplication a, const MeshNames names, long subscriptions) {
  auto j = entityRow(a);
  j["brokerName"] = nameOf(names.brokers, a.brokerServiceId.value);
  j["subscriptions"] = subscriptions;
  return j;
}

Json bridgeRow(const MeshBridge b, const MeshNames names) {
  auto j = entityRow(b);
  j["sourceName"] = nameOf(names.brokers, b.sourceServiceId.value);
  j["targetName"] = nameOf(names.brokers, b.targetServiceId.value);
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long brokers;
  long queues;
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
  j["maxBrokers"] = e.maxBrokers;
  j["maxQueues"] = e.maxQueues;
  j["maxMessagesPerDay"] = e.maxMessagesPerDay;
  j["maxUsers"] = e.maxUsers;
  j["brokerQuota"] = q.brokers;
  j["queueQuota"] = q.queues;
  j["messageQuota"] = q.messagesPerDay;
  j["userQuota"] = q.users;
  j["brokers"] = usage.brokers;
  j["queues"] = usage.queues;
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

Json statisticsRow(const EventMeshStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!EventMeshStatistics) {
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
  MeshNames names;
  names.brokers = ["b": "EU"];
  EventQueue q;
  q.name = "orders";
  q.brokerServiceId = BrokerServiceId("b");
  q.maxMsgSpoolUsage = 1;
  auto qr = queueRow(q, names, QueueLoad(2, 524_288), 1);
  assert(qr["brokerName"].get!string == "EU" && qr["deadMessageQueue"].type == Json.Type.null_);
  assert(qr["spoolPercent"].get!long == 50 && qr["openMessages"].get!long == 2 && qr["queueType"].get!string == "durable");
  EventMessage m;
  m.statusReason = encodeMessage("reason.queueClosed", "orders");
  assert(messageRow(m, names, "de")["statusReason"].get!string.canFind("orders")
      && messageRow(m, names, "en")["publishedAt"].type == Json.Type.null_);
  EventSchema schema;
  assert(entityRow(schema)["version"].get!string == "1.0.0" && !entityRow(schema)["shared"].get!bool);
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(1, 2, 3));
  assert(tr["queueQuota"].get!long == 10 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
}
