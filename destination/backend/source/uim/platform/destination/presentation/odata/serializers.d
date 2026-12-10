/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names of referenced resources, counts, totals) are passed in by the
/// engine, which computes them once per request. Password hashes are never
/// part of a row.
module uim.platform.destination.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.destination;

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

// ── destinations ──────────────────────────────────────────────────────────

/// Names of the objects a destination row refers to.
struct DestinationFacts {
  string[string] certificates; /// id → name
  string[string] fragments; /// id → name
}

/// language: of the check message.
Json destinationRow(const Destination d, const DestinationFacts f, string language) {
  auto j = auditRow(d);
  j["name"] = d.name;
  j["description"] = d.description;
  j["destinationType"] = cast(string) d.destinationType;
  j["url"] = textOrNull(d.url);
  j["proxyType"] = cast(string) d.proxyType;
  j["locationId"] = textOrNull(d.locationId);
  j["authentication"] = cast(string) d.authentication;
  j["user"] = textOrNull(d.user);
  j["password"] = Json(null); // write-only
  j["hasPassword"] = d.password.length > 0;
  j["clientId"] = textOrNull(d.clientId);
  j["clientSecret"] = Json(null);
  j["hasClientSecret"] = d.clientSecret.length > 0;
  j["tokenServiceUrl"] = textOrNull(d.tokenServiceUrl);
  j["tokenServiceUser"] = textOrNull(d.tokenServiceUser);
  j["tokenServicePassword"] = Json(null);
  j["hasTokenServicePassword"] = d.tokenServicePassword.length > 0;
  j["keyStoreId"] = textOrNull(d.keyStoreId.value);
  j["keyStoreName"] = textOrNull(f.certificates.get(d.keyStoreId.value, ""));
  j["trustStoreId"] = textOrNull(d.trustStoreId.value);
  j["trustStoreName"] = textOrNull(f.certificates.get(d.trustStoreId.value, ""));
  j["level"] = cast(string) d.level;
  j["serviceInstance"] = textOrNull(d.serviceInstance);
  list(j, "fragments", d.fragments);
  j["fragmentNames"] = d.fragments.map!(id => f.fragments.get(id, id)).join(", ");
  list(j, "properties", d.properties, "\n");
  j["status"] = cast(string) d.status;
  j["checkStatus"] = cast(string) d.checkStatus;
  j["checkMessage"] = textOrNull(decodeMessage(language, d.checkMessage));
  j["checkedAt"] = isoTime(d.checkedAt);
  j["lookups"] = d.lookups;
  j["lastLookupAt"] = isoTime(d.lastLookupAt);
  return j;
}

Json fragmentRow(const DestinationFragment f, long destinations) {
  auto j = auditRow(f);
  j["name"] = f.name;
  j["description"] = f.description;
  j["url"] = textOrNull(f.url);
  j["proxyType"] = textOrNull(f.proxyType);
  j["locationId"] = textOrNull(f.locationId);
  j["authentication"] = textOrNull(f.authentication);
  j["user"] = textOrNull(f.user);
  j["password"] = Json(null);
  j["hasPassword"] = f.password.length > 0;
  j["clientId"] = textOrNull(f.clientId);
  j["clientSecret"] = Json(null);
  j["hasClientSecret"] = f.clientSecret.length > 0;
  j["tokenServiceUrl"] = textOrNull(f.tokenServiceUrl);
  j["tokenServiceUser"] = textOrNull(f.tokenServiceUser);
  j["tokenServicePassword"] = Json(null);
  j["keyStoreId"] = textOrNull(f.keyStoreId.value);
  j["trustStoreId"] = textOrNull(f.trustStoreId.value);
  list(j, "properties", f.properties, "\n");
  j["overrides"] = f.overrides.join(", ");
  j["destinationCount"] = destinations;
  return j;
}

Json certificateRow(const Certificate c, long usage, long now, long warningDays) {
  auto j = auditRow(c);
  j["name"] = c.name;
  j["description"] = c.description;
  j["kind"] = cast(string) c.kind;
  j["format"] = cast(string) c.format_;
  j["content"] = Json(null); // write-only
  j["password"] = Json(null);
  j["hasPassword"] = c.password.length > 0;
  j["subject"] = textOrNull(c.subject);
  j["issuer"] = textOrNull(c.issuer);
  j["serialNumber"] = textOrNull(c.serialNumber);
  j["fingerprint"] = textOrNull(c.fingerprint);
  j["validFrom"] = isoTime(c.validFrom);
  j["validTo"] = isoTime(c.validTo);
  j["certificateStatus"] = cast(string) c.statusAt(now, warningDays);
  j["daysLeft"] = c.daysLeft(now);
  j["usage"] = usage;
  return j;
}

/// The lookup result as a row of the LookupResult type (JSON texts).
Json lookupRow(const LookupResult r) @trusted {
  auto full = r.toJson();
  auto j = Json.emptyObject;
  j["destinationId"] = r.destinationId;
  j["owner"] = r.owner;
  j["fragments"] = r.fragments.join(", ");
  j["configuration"] = full["destinationConfiguration"].toPrettyString;
  j["authTokens"] = full["authTokens"].toPrettyString;
  j["certificates"] = full["certificates"].toPrettyString;
  j["response"] = full.toPrettyString;
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long destinations;
  long certificates;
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
  j["maxDestinations"] = e.maxDestinations;
  j["maxCertificates"] = e.maxCertificates;
  j["maxFragments"] = e.maxFragments;
  j["destinationQuota"] = q.destinations;
  j["certificateQuota"] = q.certificates;
  j["fragmentQuota"] = q.fragments;
  j["destinations"] = usage.destinations;
  j["certificates"] = usage.certificates;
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

Json statisticsRow(const DstStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!DstStatistics) {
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
  Destination d;
  d.name = "ERP";
  d.password = "enc:v1:secret";
  d.keyStoreId = CertificateId("c1");
  d.fragments = ["f1"];
  d.properties = ["a=1", "b=2"];
  d.checkMessage = encodeMessage("check.refused", "401");
  auto dr = destinationRow(d, DestinationFacts(["c1": "erp.p12"], ["f1": "prod"]), "de");
  assert(dr["password"].type == Json.Type.null_ && dr["hasPassword"].get!bool && !dr.toString.canFind("enc:v1"));
  assert(dr["keyStoreName"].get!string == "erp.p12" && dr["fragmentNames"].get!string == "prod");
  assert(dr["propertiesText"].get!string == "a=1\nb=2" && dr["checkMessage"].get!string.startsWith("Erreichbar"));
  Certificate c;
  c.content = "enc:v1:pem";
  c.validTo = parseIsoTime("2026-06-20");
  auto cr = certificateRow(c, 2, parseIsoTime("2026-06-01"), 30);
  assert(cr["content"].type == Json.Type.null_ && cr["certificateStatus"].get!string == "expiring" && cr["daysLeft"].get!long == 19);
  DestinationFragment f;
  f.url = "https://x";
  assert(fragmentRow(f, 3)["overrides"].get!string == "url" && fragmentRow(f, 3)["destinationCount"].get!long == 3);
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 1, 3));
  assert(tr["destinationQuota"].get!long == 10 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
  assert(resultJson(SeedResult(1, 2, 3))["destinations"].get!long == 3);
}
