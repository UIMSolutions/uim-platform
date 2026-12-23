/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (counts, rights) are passed in by the engine, which computes them once per
/// request. Password hashes and credentials are never part of a row; findings
/// are rendered in the caller's language.
module uim.platform.build_apps.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.build_apps;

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

// ── design ────────────────────────────────────────────────────────────────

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
        j[apiName(name)] = isoTime(v); // the only long members of the design model are times
      else static if (is(M == string[]))
        list(j, name, v);
      else
        j[apiName(name)] = v;
    }}
}

/// Rights of the caller in the project of an application.
struct ProjectRights {
  string role; /// project role ("" = no member)
  bool canEdit;
  bool canBuild;
  bool canManage;
}

ProjectRights projectRightsOf(const ProjectMember[] members, const Application a, const Caller caller) {
  ProjectRights r;
  foreach (m; members)
    if (m.applicationId == a.id && m.userId == caller.user && m.isActive)
      r.role = cast(string) m.role;
  auto all = caller.trusted || caller.has(adminScope);
  auto user = caller.user.value;
  r.canEdit = !a.isArchived && caller.has(designScope) && (all || hasProjectRole(members, a.id.value, user, editorRoles));
  r.canBuild = !a.isArchived && caller.has(buildScope) && (all || hasProjectRole(members, a.id.value, user, builderRoles));
  r.canManage = caller.has(designScope) && (all || hasProjectRole(members, a.id.value, user, ownerRoles));
  return r;
}

Json applicationRow(const Application a, long pages, const ProjectRights rights) {
  auto j = auditRow(a);
  put(j, a);
  j["pages"] = pages;
  j["myRole"] = textOrNull(rights.role);
  j["canEdit"] = rights.canEdit;
  j["canBuild"] = rights.canBuild;
  j["canManage"] = rights.canManage;
  return j;
}

Json pageRow(const Page p, string applicationName) {
  auto j = auditRow(p);
  put(j, p);
  j["componentCount"] = p.componentIds.length;
  j["applicationName"] = applicationName;
  return j;
}

Json componentRow(const UIComponent c, long usedBy) {
  auto j = auditRow(c);
  put(j, c);
  j["usedBy"] = usedBy;
  return j;
}

Json dataEntityRow(const DataEntity e, string applicationName) {
  auto j = auditRow(e);
  put(j, e);
  j["fieldCount"] = e.fieldNames.length;
  j["applicationName"] = applicationName;
  return j;
}

Json connectionRow(const DataConnection c, string applicationName) {
  auto j = auditRow(c);
  put!(["credentials"])(j, c);
  j["credentials"] = Json(null); // write-only
  j["hasCredentials"] = c.hasCredentials;
  j["complete"] = c.isComplete;
  j["applicationName"] = applicationName;
  return j;
}

Json flowRow(const LogicFlow f, string applicationName) {
  auto j = auditRow(f);
  put(j, f);
  j["nodeCount"] = jsonCount(f.nodes);
  j["applicationName"] = applicationName;
  return j;
}

Json memberRow(const ProjectMember m, string applicationName) {
  auto j = auditRow(m);
  put(j, m);
  j["applicationName"] = applicationName;
  return j;
}

/// The findings in a language (array of objects).
Json findingsJson(const Finding[] findings, string language) {
  auto a = Json.emptyArray;
  foreach (f; findings)
    a ~= f.toJson(language);
  return a;
}

/// A build; the findings as JSON text and the log as one text (OData strings).
/// The bundle is a download of its own.
Json buildRow(const AppBuild b, string language) {
  auto j = auditRow(b);
  put!(["buildLog", "findings", "artifact"])(j, b);
  j["buildLog"] = b.buildLog.join("\n");
  j["findings"] = findingsJson(b.findings, language).toString;
  j["artifactBytes"] = b.artifact.length;
  j["durationMicros"] = b.durationMicros;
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
  long applications;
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
  j["maxApplications"] = e.maxApplications;
  j["maxBuildsPerDay"] = e.maxBuildsPerDay;
  j["maxUsers"] = e.maxUsers;
  j["applicationQuota"] = q.applications;
  j["buildQuota"] = q.buildsPerDay;
  j["userQuota"] = q.users;
  j["applications"] = usage.applications;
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
  j["applicationId"] = textOrNull(h.applicationId);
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

Json statisticsRow(const BuildAppsStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!BuildAppsStatistics) {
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
  DataConnection c;
  c.credentials = "enc:v1:topsecret";
  auto cr = connectionRow(c, "Shop");
  assert(!cr.toString.canFind("topsecret") && cr["hasCredentials"].get!bool && cr["credentials"].type == Json.Type.null_);
  Application a;
  a.id = ApplicationId("a");
  auto ar = applicationRow(a, 3, projectRightsOf([], a, Caller.withScopes("ada", ["Read", "Build", "Design"])));
  assert(ar["version"].get!string == "1.0.0" && ar["supportedLanguagesText"].get!string == "en" && ar["pages"].get!long == 3);
  assert(ar["lastBuildAt"].type == Json.Type.null_ && !ar["canEdit"].get!bool, "design rights need a membership");
  assert(projectRightsOf([], a, Caller.system).canManage);
  AppBuild b;
  b.artifact = `{"x":1}`;
  b.findings = [Finding(FindingSeverity.error, "noPages", "application", "a", ["Shop"])];
  auto de = buildRow(b, "de");
  assert(de["artifactBytes"].get!long == 7 && "artifact" !in de);
  assert(parseJsonString(de["findings"].get!string)[0]["message"].get!string.canFind("Seiten"));
  TenantEntry e;
  e.plan = TenantPlan.free;
  auto tr = tenantRow(e, TenantUsage(2, 3));
  assert(tr["applicationQuota"].get!long == 5 && tr["adminPassword"].type == Json.Type.null_ && tr["users"].get!long == 3);
}
