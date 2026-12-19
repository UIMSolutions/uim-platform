/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names of referenced resources, counts, totals) are passed in by the
/// engine, which computes them once per request. Password hashes are never
/// part of a row.
module uim.platform.keystore.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.keystore;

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

// ── keystores ─────────────────────────────────────────────────────────────

/// What the key entries of a keystore add up to.
struct KeystoreFacts {
  long entryCount;
  ValidityStatus validity = ValidityStatus.unknown; /// the worst state of its entries
  long expiresAt; /// the earliest end of validity (std time, 0 = none)

  /// Summarizes the entries of one keystore at `now`.
  static KeystoreFacts of(const KeyEntry[] entries, long now, long warningDays) {
    KeystoreFacts f;
    f.entryCount = entries.length;
    foreach (e; entries) {
      auto state = e.statusAt(now, warningDays);
      if (rank(state) > rank(f.validity))
        f.validity = state;
      if (e.validTo > 0 && (f.expiresAt == 0 || e.validTo < f.expiresAt))
        f.expiresAt = e.validTo;
    }
    return f;
  }

  private static int rank(ValidityStatus s) pure {
    final switch (s) {
    case ValidityStatus.unknown:
      return 0;
    case ValidityStatus.valid:
      return 1;
    case ValidityStatus.notYetValid:
      return 2;
    case ValidityStatus.expiring:
      return 3;
    case ValidityStatus.expired:
      return 4;
    }
  }
}

Json keystoreRow(const Keystore k, const KeystoreFacts f) {
  auto j = auditRow(k);
  j["name"] = k.name;
  j["description"] = k.description;
  j["format"] = cast(string) k.format_;
  j["level"] = cast(string) k.level;
  j["accountId"] = k.accountId;
  j["applicationId"] = textOrNull(k.applicationId);
  j["subscriptionId"] = textOrNull(k.subscriptionId);
  j["owner"] = k.owner;
  j["content"] = Json(null); // write-only
  j["password"] = Json(null);
  j["hasPassword"] = k.hasPassword;
  j["fingerprint"] = textOrNull(k.fingerprint);
  j["sizeBytes"] = k.sizeBytes;
  j["fileEntries"] = k.fileEntries;
  j["status"] = cast(string) k.status;
  j["entryCount"] = f.entryCount;
  j["validity"] = cast(string) f.validity;
  j["expiresAt"] = isoTime(f.expiresAt);
  j["lookups"] = k.lookups;
  j["lastLookupAt"] = isoTime(k.lastLookupAt);
  return j;
}

Json keyEntryRow(const KeyEntry e, string keystoreName, long now, long warningDays) {
  auto j = auditRow(e);
  j["keystoreId"] = e.keystoreId.value;
  j["keystoreName"] = textOrNull(keystoreName);
  j["alias"] = e.alias_;
  j["description"] = e.description;
  j["entryType"] = cast(string) e.entryType;
  j["format"] = cast(string) e.format_;
  j["content"] = Json(null); // write-only
  j["keyAlgorithm"] = textOrNull(e.keyAlgorithm);
  j["subject"] = textOrNull(e.subject);
  j["issuer"] = textOrNull(e.issuer);
  j["serialNumber"] = textOrNull(e.serialNumber);
  j["fingerprint"] = textOrNull(e.fingerprint);
  j["chainLength"] = e.chainLength;
  j["validFrom"] = isoTime(e.validFrom);
  j["validTo"] = isoTime(e.validTo);
  j["validity"] = cast(string) e.statusAt(now, warningDays);
  j["daysLeft"] = e.validTo > 0 ? Json(e.daysLeft(now)) : Json(null);
  return j;
}

Json passwordRow(const KeyPassword p, string keystoreName) {
  auto j = auditRow(p);
  j["alias"] = p.alias_;
  j["description"] = p.description;
  j["accountId"] = p.accountId;
  j["applicationId"] = textOrNull(p.applicationId);
  j["owner"] = p.owner;
  j["keystoreId"] = textOrNull(p.keystoreId.value);
  j["keystoreName"] = textOrNull(keystoreName);
  j["value"] = Json(null); // write-only
  j["reads"] = p.reads;
  j["lastReadAt"] = isoTime(p.lastReadAt);
  return j;
}

/// The lookup result as a row of the LookupResult type (lists as JSON texts).
Json lookupRow(const LookupResult r) @trusted {
  auto full = r.toJson();
  auto j = Json.emptyObject;
  foreach (name; ["id", "name", "format", "level", "owner", "content", "password", "fingerprint", "sizeBytes"])
    j[name] = full[name];
  j["entries"] = full["entries"].toPrettyString;
  j["resolution"] = full["resolution"].toPrettyString;
  j["trace"] = r.steps.map!(s => (s.found ? (s.disabled ? "⊘ " : "✓ ") : "· ") ~ cast(string) s.level ~ " "
      ~ s.owner).join(" → ");
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long keystores;
  long entries;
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
  j["maxKeystores"] = e.maxKeystores;
  j["maxEntries"] = e.maxEntries;
  j["maxPasswords"] = e.maxPasswords;
  j["keystoreQuota"] = q.keystores;
  j["entryQuota"] = q.entries;
  j["passwordQuota"] = q.passwords;
  j["keystores"] = usage.keystores;
  j["entries"] = usage.entries;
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

Json statisticsRow(const KstStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!KstStatistics) {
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
  auto now = parseIsoTime("2026-06-01");
  Keystore k;
  k.name = "erp-client.p12";
  k.accountId = "acme";
  k.applicationId = "shop";
  k.level = KeystoreLevel.application;
  k.content = "enc:v1:file";
  k.password = "enc:v1:secret";
  KeyEntry e1, e2;
  e1.validTo = parseIsoTime("2026-06-20");
  e2.validTo = parseIsoTime("2027-06-01");
  auto facts = KeystoreFacts.of([e1, e2], now, 30);
  assert(facts.entryCount == 2 && facts.validity == ValidityStatus.expiring && facts.expiresAt == e1.validTo);
  auto kr = keystoreRow(k, facts);
  assert(kr["content"].type == Json.Type.null_ && kr["hasPassword"].get!bool && !kr.toString.canFind("enc:v1"));
  assert(kr["owner"].get!string == "acme/shop" && kr["validity"].get!string == "expiring");
  e1.content = "enc:v1:pem";
  auto er = keyEntryRow(e1, "erp-client.p12", now, 30);
  assert(er["content"].type == Json.Type.null_ && er["validity"].get!string == "expiring" && er["daysLeft"].get!long == 19);
  assert(keyEntryRow(KeyEntry.init, "", now, 30)["daysLeft"].type == Json.Type.null_);
  KeyPassword p;
  p.alias_ = "erp";
  p.accountId = "acme";
  p.value = "enc:v1:x";
  auto pr = passwordRow(p, "");
  assert(pr["value"].type == Json.Type.null_ && pr["owner"].get!string == "acme" && pr["keystoreName"].type == Json.Type.null_);
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 1, 3));
  assert(tr["keystoreQuota"].get!long == 10 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
  assert(resultJson(SeedResult(1, 2, 3))["passwords"].get!long == 3);
}
