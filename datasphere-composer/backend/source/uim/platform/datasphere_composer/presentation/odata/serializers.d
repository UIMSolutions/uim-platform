/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (counts, rights) are passed in by the engine, which computes them once per
/// request. Password hashes are never part of a row; findings are rendered in
/// the caller's language.
module uim.platform.datasphere_composer.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.datasphere_composer;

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

// ── composition model ─────────────────────────────────────────────────────

/// The members of an entity under their API names: enums as text, ids as text
/// or null, times (long members ending in "At") as ISO texts, optional texts as
/// they are. The audit members come from auditRow.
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

Json providerRow(const DataProvider p, long products) {
  auto j = auditRow(p);
  put(j, p);
  j["dataProductCount"] = products;
  return j;
}

Json productRow(const DataProduct p, string providerName, long records, string configId) {
  auto j = auditRow(p);
  put(j, p);
  j["providerName"] = providerName;
  j["attributeCount"] = p.attributes.length;
  j["recordCount"] = records;
  j["configId"] = textOrNull(configId);
  return j;
}

Json ruleRow(const UnificationRule r) {
  auto j = auditRow(r);
  put(j, r);
  return j;
}

Json configRow(const DataSourceConfig c, string productName, long mappings) {
  auto j = auditRow(c);
  put(j, c);
  j["dataProductName"] = productName;
  j["mappingCount"] = mappings;
  return j;
}

Json mappingRow(const AttributeMapping m) {
  auto j = auditRow(m);
  put(j, m);
  j["name"] = m.name;
  return j;
}

Json recordRow(const SourceRecord r) {
  auto j = auditRow(r);
  put(j, r);
  return j;
}

Json profileRow(const CustomerProfile p) {
  auto j = auditRow(p);
  put(j, p);
  j["name"] = p.name;
  return j;
}

/// The findings in a language (array of objects).
Json findingsJson(const Finding[] findings, string language) {
  auto a = Json.emptyArray;
  foreach (f; findings)
    a ~= f.toJson(language);
  return a;
}

/// A run; the findings as JSON text and the log as one text (OData strings).
Json runRow(const CompositionRun r, string language) {
  auto j = auditRow(r);
  put!(["runLog", "findings"])(j, r);
  j["runLog"] = r.runLog.join("\n");
  j["findings"] = findingsJson(r.findings, language).toString;
  j["mergeRatePercent"] = r.mergeRatePercent;
  return j;
}

Json checkRow(const Finding[] findings, string language) {
  auto j = Json.emptyObject;
  auto errors = countOf(findings, FindingSeverity.error);
  j["valid"] = errors == 0;
  j["errors"] = errors;
  j["warnings"] = countOf(findings, FindingSeverity.warning);
  j["findings"] = findingsJson(findings, language).toString;
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long dataProducts;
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
  j["maxDataProducts"] = e.maxDataProducts;
  j["maxRunsPerDay"] = e.maxRunsPerDay;
  j["maxUsers"] = e.maxUsers;
  j["productQuota"] = q.dataProducts;
  j["runQuota"] = q.runsPerDay;
  j["userQuota"] = q.users;
  j["dataProducts"] = usage.dataProducts;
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
  j["parentId"] = textOrNull(h.parentId);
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

Json statisticsRow(const ComposerStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!ComposerStatistics) {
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
  DataProduct p;
  p.id = DataProductId("bp");
  p.schema = `[{"name":"a"},{"name":"b"}]`;
  auto pr = productRow(p, "S/4", 12, "");
  assert(pr["attributeCount"].get!long == 2 && pr["recordCount"].get!long == 12 && pr["configId"].type == Json.Type.null_);
  assert(pr["schemaVersion"].get!string == "1.0.0" && pr["enabled"].get!bool && pr["namespace"].get!string == "");
  UnificationRule r;
  r.unique_ = true;
  r.identifierAttributes = ["email", "phone"];
  auto rr = ruleRow(r);
  assert(rr["unique"].get!bool && rr["identifierAttributesText"].get!string == "email, phone");
  CompositionRun run;
  run.startedAt = 0;
  run.durationMicros = 1234;
  run.processedRecords = 4;
  run.createdProfiles = 3;
  run.findings = [Finding(FindingSeverity.error, "noRules", "rule", "", [])];
  auto de = runRow(run, "de");
  assert(de["durationMicros"].get!long == 1234 && de["startedAt"].type == Json.Type.null_ && de["mergeRatePercent"].get!long == 25);
  assert(parseJsonString(de["findings"].get!string)[0]["message"].get!string.canFind("Vereinheitlichungsregel"));
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 3));
  assert(tr["productQuota"].get!long == 5 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
}
