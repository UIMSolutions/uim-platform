/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names of referenced resources, counts, totals) are passed in by the
/// engine, which computes them once per request. Password hashes are never
/// part of a row.
module uim.platform.feature_flags.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.feature_flags;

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

// ── flag management ───────────────────────────────────────────────────────

Json instanceRow(const Instance i, long flags, long enabledFlags) {
  auto j = auditRow(i);
  j["name"] = i.name;
  j["description"] = i.description;
  j["environment"] = cast(string) i.environment;
  list(j, "labels", i.labels);
  j["flagCount"] = flags;
  j["enabledFlagCount"] = enabledFlags;
  return j;
}

/// The value of a variation as JSON of the flag type (SDK answers):
/// boolean → true/false, number → number, json → the document, string → text.
Json typedVariation(FlagType type, string value) @trusted {
  if (value.length == 0)
    return Json(null);
  final switch (type) {
  case FlagType.boolean:
    return Json(value == "true");
  case FlagType.number:
    try {
      auto d = value.to!double;
      return d == cast(long) d && !value.canFind('.') ? Json(cast(long) d) : Json(d);
    } catch (Exception) {
      return Json(value);
    }
  case FlagType.json:
    try
      return parseJsonString(value);
    catch (Exception)
      return Json(value);
  case FlagType.string_:
    return Json(value);
  }
}

Json flagRow(const FeatureFlag f, string instanceName, long rules, long now) {
  auto j = auditRow(f);
  j["instanceId"] = f.instanceId.value;
  j["instanceName"] = textOrNull(instanceName);
  j["name"] = f.name;
  j["description"] = f.description;
  j["type"] = cast(string) f.type_;
  j["state"] = cast(string) f.state;
  j["enabled"] = f.isEnabled;
  list(j, "variations", f.variations, " | ");
  j["defaultVariation"] = f.defaultVariation;
  j["offVariation"] = f.offVariation;
  j["expiresAt"] = isoTime(f.expiresAt);
  j["temporary"] = f.isTemporary;
  j["expired"] = f.isExpiredAt(now);
  j["owner"] = textOrNull(f.owner);
  list(j, "labels", f.labels);
  j["ruleCount"] = rules;
  j["evaluationCount"] = f.evaluationCount;
  j["lastEvaluatedAt"] = isoTime(f.lastEvaluatedAt);
  return j;
}

Json ruleRow(const Rule r, string flagName) {
  auto j = auditRow(r);
  j["flagId"] = r.flagId.value;
  j["flagName"] = textOrNull(flagName);
  j["instanceId"] = r.instanceId.value;
  j["name"] = r.name;
  j["description"] = r.description;
  j["ruleType"] = cast(string) r.ruleType;
  j["priority"] = r.priority;
  j["enabled"] = r.enabled;
  j["variation"] = r.variation;
  list(j, "identifiers", r.identifiers);
  j["percentage"] = r.percentage;
  j["attribute"] = textOrNull(r.attribute);
  j["operator"] = cast(string) r.operator_;
  list(j, "values", r.values);
  j["summary"] = ruleSummary(r);
  j["matchedCount"] = r.matchedCount;
  j["lastMatchedAt"] = isoTime(r.lastMatchedAt);
  return j;
}

/// An evaluation answer: the variation as text and typed ("value").
Json evaluationRow(const EvaluationResult r) {
  auto j = Json.emptyObject;
  j["flagId"] = textOrNull(r.flagId);
  j["flagName"] = r.flagName;
  j["instanceId"] = r.instanceId;
  j["type"] = cast(string) r.type_;
  j["variation"] = r.variation;
  j["value"] = typedVariation(r.type_, r.variation);
  j["reason"] = cast(string) r.reason;
  j["ruleId"] = textOrNull(r.ruleId);
  j["ruleName"] = textOrNull(r.ruleName);
  j["identifier"] = r.identifier;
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
  j["parentId"] = textOrNull(n.parentId);
  return j;
}

Json searchHitRow(const SearchHit h) {
  auto j = Json.emptyObject;
  j["type"] = h.type;
  j["id"] = h.id;
  j["title"] = h.title;
  j["description"] = h.description;
  j["parentId"] = textOrNull(h.parentId);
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

Json statisticsRow(const FflStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!FflStatistics) {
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
  FeatureFlag f;
  f.name = "dark-mode";
  f.variations = ["true", "false"];
  f.expiresAt = 10;
  auto fr = flagRow(f, "Shop", 2, 20);
  assert(fr["variationsText"].get!string == "true | false" && fr["expired"].get!bool && fr["ruleCount"].get!long == 2);
  assert(fr["instanceName"].get!string == "Shop" && fr["owner"].type == Json.Type.null_);
  assert(typedVariation(FlagType.boolean, "true").get!bool && typedVariation(FlagType.number, "48").get!long == 48);
  assert(typedVariation(FlagType.number, "2.5").get!double == 2.5);
  assert(typedVariation(FlagType.json, `{"a":1}`)["a"].get!long == 1);
  assert(typedVariation(FlagType.string_, "").type == Json.Type.null_);
  Rule r;
  r.ruleType = RuleType.percentage;
  r.percentage = 25;
  assert(ruleRow(r, "dark-mode")["summary"].get!string == "25 %");
  EvaluationResult e;
  e.type_ = FlagType.boolean;
  e.variation = "false";
  e.reason = EvaluationReason.off;
  auto er = evaluationRow(e);
  assert(!er["value"].get!bool && er["reason"].get!string == "off" && er["ruleId"].type == Json.Type.null_);
  assert(resultJson(SeedResult(1, 2, 3, 4))["evaluations"].get!long == 4);
}
