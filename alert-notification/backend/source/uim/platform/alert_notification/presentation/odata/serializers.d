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

// ── catalog and instances ─────────────────────────────────────────────────

Json planRow(const ServicePlan p, long instances) {
  auto j = auditRow(p);
  j["name"] = p.name;
  j["description"] = p.description;
  j["code"] = p.code;
  j["tier"] = cast(string) p.tier;
  j["status"] = cast(string) p.status;
  list(j, "hyperscalers", p.hyperscalers);
  j["memoryMb"] = p.memoryMb;
  j["maxConnections"] = p.maxConnections;
  j["maxBindings"] = p.maxBindings;
  j["haSupported"] = p.haSupported;
  j["persistenceSupported"] = p.persistenceSupported;
  j["backupRetentionDays"] = p.backupRetentionDays;
  j["instanceCount"] = instances;
  return j;
}

/// Derived facts of an instance.
struct InstanceFacts {
  string planName;
  long keys;
  long usedBytes;
  long bindings; /// usable bindings
  long accessRules;
  long backups;
}

Json instanceRow(const ServiceInstance i, const InstanceFacts f) {
  auto j = auditRow(i);
  j["name"] = i.name;
  j["description"] = i.description;
  j["planId"] = i.planId.value;
  j["planName"] = textOrNull(f.planName);
  j["hyperscaler"] = cast(string) i.hyperscaler;
  j["region"] = i.region;
  j["redisVersion"] = cast(string) i.redisVersion;
  j["status"] = cast(string) i.status;
  j["statusMessage"] = textOrNull(i.statusMessage);
  j["memoryMb"] = i.memoryMb;
  j["maxConnections"] = i.maxConnections;
  j["haEnabled"] = i.haEnabled;
  j["tlsEnabled"] = i.tlsEnabled;
  j["persistenceMode"] = cast(string) i.persistenceMode;
  j["maxMemoryPolicy"] = cast(string) i.maxMemoryPolicy;
  j["timeoutSeconds"] = i.timeoutSeconds;
  j["notifyKeyspaceEvents"] = i.notifyKeyspaceEvents;
  j["backupEnabled"] = i.backupEnabled;
  j["backupIntervalHours"] = i.backupIntervalHours;
  j["backupRetentionDays"] = i.backupRetentionDays;
  j["host"] = textOrNull(i.host);
  j["port"] = cast(long) i.port;
  j["provisionedAt"] = isoTime(i.provisionedAt);
  j["lastBackupAt"] = isoTime(i.lastBackupAt);
  j["keyCount"] = f.keys;
  j["usedMemoryKb"] = (f.usedBytes + 1023) / 1024;
  j["memoryUsagePercent"] = i.memoryBytes > 0 ? f.usedBytes * 100 / i.memoryBytes : 0;
  j["hits"] = i.hits;
  j["misses"] = i.misses;
  j["hitRatePercent"] = i.hitRatePercent;
  j["evictedKeys"] = i.evictedKeys;
  j["expiredKeys"] = i.expiredKeys;
  j["bindingCount"] = f.bindings;
  j["accessRuleCount"] = f.accessRules;
  j["backupCount"] = f.backups;
  return j;
}

// ── connectivity ──────────────────────────────────────────────────────────

/// The password is never part of a row (ShowBindingCredentials).
Json bindingRow(const ServiceBinding b, string instanceName, long now) {
  auto j = auditRow(b);
  j["instanceId"] = b.instanceId.value;
  j["instanceName"] = textOrNull(instanceName);
  j["name"] = b.name;
  j["appName"] = b.appName;
  j["description"] = b.description;
  j["status"] = cast(string) b.status;
  j["usable"] = b.isUsableAt(now);
  j["username"] = b.username;
  j["expiresAt"] = textOrNull(validityText(b.expiresAt, true));
  j["rotatedAt"] = isoTime(b.rotatedAt);
  j["revokedAt"] = isoTime(b.revokedAt);
  return j;
}

Json accessRuleRow(const AccessRule r, string instanceName) {
  auto j = auditRow(r);
  j["instanceId"] = r.instanceId.value;
  j["instanceName"] = textOrNull(instanceName);
  j["cidr"] = r.cidr;
  j["action"] = cast(string) r.action;
  j["priority"] = r.priority;
  j["description"] = r.description;
  j["status"] = cast(string) r.status;
  return j;
}

Json credentialsRow(const BindingCredentials c) {
  return resultJson(c);
}

Json accessDecisionRow(const AccessDecision d, string instanceId, string address) {
  auto j = Json.emptyObject;
  j["instanceId"] = instanceId;
  j["address"] = address;
  j["allowed"] = d.allowed;
  j["ruleId"] = textOrNull(d.ruleId.value);
  j["reason"] = d.reason;
  return j;
}

// ── data ──────────────────────────────────────────────────────────────────

/// The snapshot is never part of a row.
Json backupRow(const Backup b, string instanceName) {
  auto j = auditRow(b);
  j["instanceId"] = b.instanceId.value;
  j["instanceName"] = textOrNull(instanceName);
  j["kind"] = cast(string) b.kind;
  j["status"] = cast(string) b.status;
  j["description"] = b.description;
  j["message"] = textOrNull(b.message);
  j["sizeKb"] = (b.sizeBytes + 1023) / 1024;
  j["keyCount"] = b.keyCount;
  j["completedAt"] = isoTime(b.completedAt);
  j["expiresAt"] = isoTime(b.expiresAt);
  j["restoredAt"] = isoTime(b.restoredAt);
  return j;
}

Json cacheEntryRow(const CacheEntry e, string instanceName, long now) {
  auto j = auditRow(e);
  j["instanceId"] = e.instanceId.value;
  j["instanceName"] = textOrNull(instanceName);
  j["key"] = e.key;
  j["entryType"] = cast(string) e.entryType;
  j["value"] = e.value;
  j["ttlSeconds"] = e.ttlSeconds;
  j["expiresAt"] = isoTime(e.expiresAt);
  j["remainingSeconds"] = e.remainingSecondsAt(now);
  j["sizeBytes"] = e.sizeBytes;
  j["hits"] = e.hits;
  j["lastAccessedAt"] = isoTime(e.lastAccessedAt);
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
  ServicePlan p;
  p.hyperscalers = ["aws", "gcp"];
  assert(planRow(p, 2)["hyperscalersText"].get!string == "aws, gcp");
  ServiceBinding b;
  b.password = "very secret password";
  b.expiresAt = validityTime("2026-01-01", "expiresAt", true);
  auto br = bindingRow(b, "cache", validityTime("2026-02-01", "date"));
  assert(!br.toString.canFind("very secret") && br["expiresAt"].get!string == "2026-01-01" && !br["usable"].get!bool);
  ServiceInstance i;
  i.memoryMb = 1;
  InstanceFacts f;
  f.usedBytes = 524_288;
  auto ir = instanceRow(i, f);
  assert(ir["memoryUsagePercent"].get!long == 50 && ir["usedMemoryKb"].get!long == 512 && ir["port"].get!long == 6380);
  assert(ir["provisionedAt"].type == Json.Type.null_);
  Backup bk;
  bk.snapshot = `[{"key":"secret"}]`;
  assert(!backupRow(bk, "cache").toString.canFind("secret"));
  CacheEntry e;
  e.key = "k";
  assert(cacheEntryRow(e, "cache", 0)["remainingSeconds"].get!long == -1);
  assert(resultJson(SeedResult(1, 2, 3, 4, 5, 6))["cacheEntries"].get!long == 6);
}
