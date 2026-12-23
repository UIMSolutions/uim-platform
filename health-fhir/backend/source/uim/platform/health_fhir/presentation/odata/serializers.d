/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names behind references, counts) are passed in by the engine, which
/// computes them once per request. Password hashes are never part of a row.
module uim.platform.health_fhir.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.health_fhir;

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

// ── FHIR resources ────────────────────────────────────────────────────────

/// A resource: its attributes, the names behind its references and the
/// computed facts; the FHIR document only for single resources.
Json resourceRow(E)(const E e, ReferenceLabels labels, long now, bool single) @trusted {
  auto j = auditRow(e);
  static foreach (name; FieldNameTuple!E)
    static if (isMapped!(E, name)) {{
      alias M = typeof(__traits(getMember, E.init, name));
      auto v = __traits(getMember, e, name);
      static if (isResourceId!M) {
        j[name] = textOrNull(v.value);
        j[nameProperty(name)] = labels[M(v.value)];
      } else static if (is(M == enum))
        j[name] = cast(string) v;
      else
        j[name] = v;
    }}
  j["displayName"] = e.label;
  static if (is(E == Observation)) {
    j["result"] = observationResult(e);
    j["abnormal"] = e.isAbnormal;
    j["critical"] = e.isCritical;
  } else static if (is(E == Encounter))
    j["open"] = e.isOpen;
  else static if (is(E == Condition))
    j["current"] = e.isActive;
  else static if (is(E == Medication))
    j["expired"] = e.isExpiredAt(now);
  else static if (is(E == MedicationRequest))
    if (e.medicationText.length == 0)
      j["displayName"] = j["medicationName"];
  j["revision"] = e.revision;
  j["content"] = single ? Json(fhirResource(e).toPrettyString) : Json(null);
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long patients;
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
  j["maxPatients"] = e.maxPatients;
  j["maxRecords"] = e.maxRecords;
  j["maxUsers"] = e.maxUsers;
  j["patientQuota"] = q.patients;
  j["recordQuota"] = q.records;
  j["userQuota"] = q.users;
  j["patients"] = usage.patients;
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
  j["patientId"] = textOrNull(n.patientId);
  return j;
}

Json searchHitRow(const SearchHit h) {
  auto j = Json.emptyObject;
  j["type"] = h.type;
  j["id"] = h.id;
  j["title"] = h.title;
  j["description"] = h.description;
  j["score"] = h.score;
  j["patientId"] = textOrNull(h.patientId);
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

Json statisticsRow(const HealthFhirStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!HealthFhirStatistics) {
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
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 3));
  assert(tr["patientQuota"].get!long == 100 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
}
