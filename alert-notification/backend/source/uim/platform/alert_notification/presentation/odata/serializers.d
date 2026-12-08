/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names of referenced resources, counts, totals) are passed in by the
/// engine, which computes them once per request. Password hashes are never
/// part of a row.
module uim.platform.alert_notification.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.alert_notification;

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
  j["createdAt"] = isoTime(e.createdAt);
  j["createdBy"] = e.createdBy.value;
  j["updatedAt"] = isoTime(e.updatedAt);
  j["updatedBy"] = e.updatedBy.value;
  return j;
}

private void list(ref Json j, string name, const string[] values, string separator = ", ") {
  j[name] = texts(values);
  j[name ~ "Text"] = values.join(separator);
}

// ── routing configuration ─────────────────────────────────────────────────

/// "severity > warning", "tag env = prod", "resourceName exists" (lists, CLI).
string conditionExpression(const Condition c) {
  immutable string[string] symbols = [
    "equals": "=", "notEquals": "≠", "lessThan": "<", "greaterThan": ">", "contains": "contains",
    "notContains": "does not contain", "startsWith": "starts with", "endsWith": "ends with", "exists": "exists",
    "notExists": "does not exist"
  ];
  auto property = c.propertyKey == PropertyKey.tag ? "tag " ~ c.tagKey : cast(string) c.propertyKey;
  auto op = symbols.get(cast(string) c.predicate, cast(string) c.predicate);
  return needsValue(c.predicate) ? property ~ " " ~ op ~ " " ~ c.propertyValue : property ~ " " ~ op;
}

Json conditionRow(const Condition c, long subscriptions) {
  auto j = auditRow(c);
  j["name"] = c.name;
  j["description"] = c.description;
  j["propertyKey"] = cast(string) c.propertyKey;
  j["tagKey"] = textOrNull(c.tagKey);
  j["predicate"] = cast(string) c.predicate;
  j["propertyValue"] = c.propertyValue;
  j["mandatory"] = c.mandatory;
  j["expression"] = conditionExpression(c);
  list(j, "labels", c.labels);
  j["subscriptionCount"] = subscriptions;
  return j;
}

Json actionRow(const Action a, string fallbackName, long subscriptions) {
  auto j = auditRow(a);
  j["name"] = a.name;
  j["description"] = a.description;
  j["type"] = cast(string) a.type_;
  j["state"] = cast(string) a.state;
  j["destination"] = a.destination;
  j["fallbackActionId"] = textOrNull(a.fallbackActionId);
  j["fallbackActionName"] = textOrNull(fallbackName);
  list(j, "labels", a.labels);
  j["deliveredCount"] = a.deliveredCount;
  j["failedCount"] = a.failedCount;
  j["lastDeliveredAt"] = isoTime(a.lastDeliveredAt);
  j["lastFailedAt"] = isoTime(a.lastFailedAt);
  j["subscriptionCount"] = subscriptions;
  return j;
}

/// conditionIdsText / actionIdsText carry the names (ids as fallback).
Json subscriptionRow(const Subscription s, const string[string] conditionNames, const string[string] actionNames,
  long now) {
  auto j = auditRow(s);
  j["name"] = s.name;
  j["description"] = s.description;
  j["conditionIds"] = texts(s.conditionIds);
  j["conditionIdsText"] = s.conditionIds.map!(id => conditionNames.get(id, id)).join(", ");
  j["actionIds"] = texts(s.actionIds);
  j["actionIdsText"] = s.actionIds.map!(id => actionNames.get(id, id)).join(", ");
  j["state"] = cast(string) s.state;
  j["active"] = s.isActiveAt(now);
  j["snoozedUntil"] = s.isSnoozedAt(now) ? isoTime(s.snoozedUntil) : Json(null);
  list(j, "labels", s.labels);
  j["matchedCount"] = s.matchedCount;
  j["lastMatchedAt"] = isoTime(s.lastMatchedAt);
  return j;
}

// ── events and deliveries ─────────────────────────────────────────────────

/// The routing preview (ids comma separated: complex types have no collections).
Json previewRow(const RoutingPreview p) {
  auto j = Json.emptyObject;
  j["subscriptionIds"] = p.subscriptionIds.join(",");
  j["actionIds"] = p.actionIds.join(",");
  j["subscriptionsText"] = p.subscriptionsText;
  j["actionsText"] = p.actionsText;
  return j;
}

Json eventRow(const AlertEvent e, const string[string] subscriptionNames) {
  auto j = auditRow(e);
  j["eventType"] = e.eventType;
  j["category"] = cast(string) e.category;
  j["severity"] = cast(string) e.severity;
  j["subject"] = e.subject;
  j["body"] = e.body;
  j["region"] = textOrNull(e.region);
  j["resourceName"] = textOrNull(e.resourceName);
  j["resourceType"] = textOrNull(e.resourceType);
  j["resourceInstance"] = textOrNull(e.resourceInstance);
  list(j, "tags", e.tags);
  j["eventTimestamp"] = isoTime(e.eventTimestamp);
  j["status"] = cast(string) e.status;
  j["subscriptionsText"] = e.subscriptionIds.map!(id => subscriptionNames.get(id, id)).join(", ");
  j["deliveryCount"] = e.deliveryCount;
  j["deliveredCount"] = e.deliveredCount;
  j["pendingCount"] = e.pendingCount;
  j["failedCount"] = e.failedCount;
  return j;
}

Json deliveryRow(const Delivery d, string subscriptionName, string actionName) {
  auto j = auditRow(d);
  j["eventId"] = d.eventId.value;
  j["eventType"] = d.eventType;
  j["severity"] = cast(string) d.severity;
  j["subject"] = d.subject;
  j["subscriptionId"] = textOrNull(d.subscriptionId.value);
  j["subscriptionName"] = textOrNull(subscriptionName);
  j["actionId"] = d.actionId.value;
  j["actionName"] = textOrNull(actionName);
  j["actionType"] = cast(string) d.actionType;
  j["status"] = cast(string) d.status;
  j["stored"] = d.isStored;
  j["attempts"] = cast(long) d.attempts;
  j["lastAttemptAt"] = isoTime(d.lastAttemptAt);
  j["nextAttemptAt"] = isoTime(d.nextAttemptAt);
  j["deliveredAt"] = isoTime(d.deliveredAt);
  j["message"] = textOrNull(d.message);
  j["viaFallback"] = d.viaFallback;
  j["test"] = d.test;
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

Json statisticsRow(const AnsStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!AnsStatistics) {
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
  Condition c;
  c.propertyKey = PropertyKey.severity;
  c.predicate = Predicate.greaterThan;
  c.propertyValue = "warning";
  assert(conditionRow(c, 2)["expression"].get!string == "severity > warning");
  c.propertyKey = PropertyKey.tag;
  c.tagKey = "env";
  c.predicate = Predicate.exists;
  assert(conditionExpression(c) == "tag env exists");
  Subscription s;
  s.conditionIds = ["c1", "gone"];
  s.snoozedUntil = 50;
  auto sr = subscriptionRow(s, ["c1": "Critical"], null, 10);
  assert(sr["conditionIdsText"].get!string == "Critical, gone" && !sr["active"].get!bool);
  assert(subscriptionRow(s, null, null, 60)["snoozedUntil"].type == Json.Type.null_, "an ended snooze");
  AlertEvent e;
  e.tags = ["env=prod", "team=ops"];
  e.subscriptionIds = ["s1"];
  auto er = eventRow(e, ["s1": "Ops"]);
  assert(er["tagsText"].get!string == "env=prod, team=ops" && er["subscriptionsText"].get!string == "Ops");
  assert(er["region"].type == Json.Type.null_);
  Delivery d;
  d.actionType = ActionType.store;
  d.status = DeliveryStatus.delivered;
  assert(deliveryRow(d, "", "Store")["stored"].get!bool);
  assert(resultJson(SeedResult(1, 2, 3, 4, 5))["deliveries"].get!long == 5);
}
