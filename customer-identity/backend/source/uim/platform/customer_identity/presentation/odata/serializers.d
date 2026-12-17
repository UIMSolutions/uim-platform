/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names of referenced resources, counts, totals) are passed in by the
/// engine, which computes them once per request. Password hashes are never
/// part of a row.
module uim.platform.customer_identity.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.customer_identity;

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

// ── customers ─────────────────────────────────────────────────────────────

/// What a customer row shows of the customer's identities, sessions and consents.
struct CustomerFacts {
  long identities;
  long activeSessions;
  long consents;
}

Json customerRow(const Customer c, const CustomerFacts f, long now) {
  auto j = auditRow(c);
  j["email"] = c.email;
  j["firstName"] = c.firstName;
  j["lastName"] = c.lastName;
  j["fullName"] = c.fullName;
  j["phone"] = textOrNull(c.phone);
  j["locale"] = c.locale;
  j["country"] = textOrNull(c.country);
  j["birthDate"] = textOrNull(c.birthDate);
  j["gender"] = cast(string) c.gender;
  list(j, "segments", c.segments);
  j["profileData"] = textOrNull(c.profileData);
  j["status"] = cast(string) c.status;
  j["source"] = cast(string) c.source;
  j["emailVerified"] = c.emailVerified;
  j["emailVerifiedAt"] = isoTime(c.emailVerifiedAt);
  j["password"] = Json(null); // write-only
  j["hasPassword"] = c.hasPassword;
  j["passwordChangedAt"] = isoTime(c.passwordChangedAt);
  j["failedLogins"] = c.failedLogins;
  j["temporarilyLocked"] = c.isTemporarilyLockedAt(now);
  j["lockedUntil"] = isoTime(c.isTemporarilyLockedAt(now) ? c.lockedUntil : 0);
  j["lockReason"] = textOrNull(c.lockReason);
  j["lastLoginAt"] = isoTime(c.lastLoginAt);
  j["lastLoginIp"] = textOrNull(c.lastLoginIp);
  j["loginCount"] = c.loginCount;
  j["identityCount"] = f.identities;
  j["activeSessions"] = f.activeSessions;
  j["consentCount"] = f.consents;
  return j;
}

Json sessionRow(const CustomerSession s, string customerEmail, long now) {
  auto j = auditRow(s);
  j["customerId"] = s.customerId.value;
  j["customerEmail"] = textOrNull(customerEmail);
  j["method"] = cast(string) s.method;
  j["providerId"] = textOrNull(s.providerId);
  j["ipAddress"] = textOrNull(s.ipAddress);
  j["userAgent"] = textOrNull(s.userAgent);
  j["device"] = textOrNull(s.device);
  j["startedAt"] = isoTime(s.startedAt);
  j["expiresAt"] = isoTime(s.expiresAt);
  j["lastSeenAt"] = isoTime(s.lastSeenAt);
  j["endedAt"] = isoTime(s.endedAt);
  j["status"] = cast(string)(s.status == SessionStatus.active && !s.isActiveAt(now) ? SessionStatus.expired : s.status);
  j["endReason"] = textOrNull(s.endReason);
  j["active"] = s.isActiveAt(now);
  return j;
}

Json identityRow(const SocialIdentity i, string customerEmail, string providerName) {
  auto j = auditRow(i);
  j["customerId"] = i.customerId.value;
  j["customerEmail"] = textOrNull(customerEmail);
  j["providerId"] = i.providerId;
  j["providerName"] = textOrNull(providerName);
  j["providerType"] = cast(string) i.providerType;
  j["externalId"] = i.externalId;
  j["email"] = textOrNull(i.email);
  j["displayName"] = textOrNull(i.displayName);
  j["linkedAt"] = isoTime(i.linkedAt);
  j["lastLoginAt"] = isoTime(i.lastLoginAt);
  j["logins"] = i.logins;
  return j;
}

/// statement: the current statement of the record (ConsentStatement.init if deleted).
Json consentRow(const ConsentRecord r, string customerEmail, const ConsentStatement statement, long now) {
  auto j = auditRow(r);
  j["customerId"] = r.customerId.value;
  j["customerEmail"] = textOrNull(customerEmail);
  j["statementId"] = r.statementId;
  j["statementName"] = textOrNull(statement.name);
  j["consentType"] = statement.isNull ? Json(null) : Json(cast(string) statement.consentType);
  j["statementVersion"] = r.statementVersion;
  j["currentVersion"] = textOrNull(statement.version_);
  j["status"] = cast(string) r.status;
  j["state"] = cast(string)(statement.isNull ? (r.status == ConsentStatus.withdrawn ? ConsentState.withdrawn
      : ConsentState.granted) : consentStateOf(statement, r, now));
  j["source"] = cast(string) r.source;
  j["grantedAt"] = isoTime(r.grantedAt);
  j["withdrawnAt"] = isoTime(r.withdrawnAt);
  j["expiresAt"] = isoTime(r.expiresAt);
  j["ipAddress"] = textOrNull(r.ipAddress);
  j["locale"] = textOrNull(r.locale);
  j["note"] = textOrNull(r.note);
  return j;
}

Json customerEventRow(const CustomerEvent e, string customerEmail) {
  auto j = auditRow(e);
  j["customerId"] = e.customerId.value;
  j["customerEmail"] = textOrNull(customerEmail);
  j["action"] = cast(string) e.action;
  j["success"] = e.success;
  j["ipAddress"] = textOrNull(e.ipAddress);
  j["userAgent"] = textOrNull(e.userAgent);
  j["details"] = textOrNull(e.details);
  return j;
}

// ── configuration ─────────────────────────────────────────────────────────

/// Consents of a statement by state.
struct StatementFacts {
  long granted;
  long outdated;
  long withdrawn;
}

Json statementRow(const ConsentStatement s, const StatementFacts f) {
  auto j = auditRow(s);
  j["name"] = s.name;
  j["description"] = s.description;
  j["consentType"] = cast(string) s.consentType;
  j["legalBasis"] = cast(string) s.legalBasis;
  j["version"] = s.version_;
  j["documentUrl"] = textOrNull(s.documentUrl);
  j["text"] = s.text;
  j["required"] = s.required;
  j["active"] = s.active;
  j["validDays"] = s.validDays;
  j["granted"] = f.granted;
  j["outdated"] = f.outdated;
  j["withdrawn"] = f.withdrawn;
  return j;
}

Json providerRow(const IdentityProvider p, long linkedIdentities) {
  auto j = auditRow(p);
  j["name"] = p.name;
  j["description"] = p.description;
  j["providerType"] = cast(string) p.providerType;
  j["clientId"] = textOrNull(p.clientId);
  j["clientSecret"] = Json(null); // write-only
  j["secretHint"] = p.secretHint.length ? Json("…" ~ p.secretHint) : Json(null);
  j["issuerUrl"] = textOrNull(p.issuerUrl);
  j["metadataUrl"] = textOrNull(p.metadataUrl);
  j["redirectUri"] = textOrNull(p.redirectUri);
  list(j, "scopes", p.scopes);
  list(j, "attributeMapping", p.attributeMapping, "\n");
  j["status"] = cast(string) p.status;
  j["allowRegistration"] = p.allowRegistration;
  j["linkByEmail"] = p.linkByEmail;
  j["buttonText"] = textOrNull(p.buttonText);
  j["logins"] = p.logins;
  j["lastLoginAt"] = isoTime(p.lastLoginAt);
  j["linkedIdentities"] = linkedIdentities;
  return j;
}

Json screenSetRow(const ScreenSet s) {
  auto j = auditRow(s);
  j["name"] = s.name;
  j["description"] = s.description;
  j["flow"] = cast(string) s.flow;
  j["html"] = s.html;
  j["css"] = s.css;
  list(j, "locales", s.locales);
  j["version"] = s.version_;
  j["status"] = cast(string) s.status;
  j["publishedAt"] = isoTime(s.publishedAt);
  j["publishedBy"] = textOrNull(s.publishedBy);
  j["revision"] = s.revision;
  return j;
}

Json policyRow(const SitePolicy p) @trusted {
  auto j = auditRow(p);
  static foreach (name; FieldNameTuple!SitePolicyInput) {
    static if (is(typeof(__traits(getMember, p, name)) == enum))
      j[name] = cast(string) __traits(getMember, p, name);
    else
      j[name] = __traits(getMember, p, name);
  }
  j["active"] = p.active;
  return j;
}

/// secret: the plain secret right after its creation ("" otherwise).
Json accountRow(const ServiceAccount a, long now, string secret = "") {
  auto j = auditRow(a);
  j["name"] = a.name;
  j["description"] = a.description;
  list(j, "scopes", a.scopes);
  j["status"] = cast(string) a.status;
  j["expiresAt"] = a.expiresAt > 0 ? Json(validityText(a.expiresAt, true)) : Json(null);
  j["secretHint"] = a.secretHint.length ? Json("…" ~ a.secretHint) : Json(null);
  j["secretCreatedAt"] = isoTime(a.secretCreatedAt);
  j["lastUsedAt"] = isoTime(a.lastUsedAt);
  j["usable"] = a.isUsableAt(now);
  j["secret"] = textOrNull(secret);
  return j;
}

// ── multi tenancy ─────────────────────────────────────────────────────────

/// Usage of a tenant (rows of the registry).
struct TenantUsage {
  long customers;
  long providers;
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
  j["maxCustomers"] = e.maxCustomers;
  j["maxIdentityProviders"] = e.maxIdentityProviders;
  j["maxApplications"] = e.maxApplications;
  j["customerQuota"] = q.customers;
  j["providerQuota"] = q.identityProviders;
  j["applicationQuota"] = q.applications;
  j["customers"] = usage.customers;
  j["providers"] = usage.providers;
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

Json statisticsRow(const CidStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!CidStatistics) {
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
  Customer c;
  c.email = "ada@example.com";
  c.firstName = "Ada";
  c.lastName = "Lovelace";
  c.passwordHash = "pbkdf2-sha256$1$x$y";
  c.verificationHash = "0123abcd";
  c.lockedUntil = 100;
  c.segments = ["vip"];
  auto cr = customerRow(c, CustomerFacts(1, 2, 3), 50);
  assert(!cr.toString.canFind("pbkdf2") && !cr.toString.canFind("0123abcd") && cr["hasPassword"].get!bool);
  assert(cr["temporarilyLocked"].get!bool && cr["fullName"].get!string == "Ada Lovelace" && cr["segmentsText"].get!string == "vip");
  assert(customerRow(c, CustomerFacts.init, 200)["lockedUntil"].type == Json.Type.null_);
  CustomerSession s;
  s.tokenHash = "deadbeef";
  s.expiresAt = 10;
  auto sr = sessionRow(s, "ada@example.com", 20);
  assert(!sr.toString.canFind("deadbeef") && sr["status"].get!string == "expired" && !sr["active"].get!bool);
  IdentityProvider p;
  p.clientSecret = "enc:v1:abc";
  p.secretHint = "wxyz";
  auto pr = providerRow(p, 4);
  assert(!pr.toString.canFind("enc:v1") && pr["secretHint"].get!string == "…wxyz" && pr["linkedIdentities"].get!long == 4);
  ConsentStatement st;
  st.id = ConsentStatementId("terms");
  st.name = "Terms";
  st.version_ = "2.0.0";
  ConsentRecord r;
  r.id = ConsentRecordId("r1");
  r.statementId = "terms";
  r.statementVersion = "1.0.0";
  auto rr = consentRow(r, "", st, 0);
  assert(rr["state"].get!string == "outdated" && rr["currentVersion"].get!string == "2.0.0");
  assert(policyRow(defaultSitePolicy())["passwordStrength"].get!string == "medium");
  ServiceAccount a;
  a.secretHash = "pbkdf2$secret";
  a.secretHint = "abcd";
  auto ar = accountRow(a, 0, "the-secret");
  assert(!ar.toString.canFind("pbkdf2") && ar["secretHint"].get!string == "…abcd" && ar["secret"].get!string == "the-secret");
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 1, 3));
  assert(tr["customerQuota"].get!long == 1000 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
  assert(resultJson(SeedResult(1, 2, 3, 4))["customers"].get!long == 4);
}
