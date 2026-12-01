/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names of referenced resources, counts, version states) are passed in by
/// the engine, which computes them once per request. Password hashes are
/// never part of a row. flexDataJson is the SAPUI5 flex data payload.
module uim.platform.ui_flexibility.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.ui_flexibility;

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

/// Facts of an application derived from its content.
struct ApplicationFacts {
  bool served;
  string activeVersionId;
  long activeVersionNumber;
  string draftVersionId;
  long changes;
  long variants;
  long versions;
  long personalizations;
}

/// Version facts of CUSTOMER layer content.
struct VersionFacts {
  string status; /// "" for unversioned content
  long number;
}

// ── flexibility ───────────────────────────────────────────────────────────

Json applicationRow(const FlexApplication a, const ApplicationFacts f) {
  auto j = auditRow(a);
  j["name"] = a.name;
  j["description"] = a.description;
  j["namespace"] = a.namespace;
  j["appVersion"] = a.appVersion;
  j["owner"] = a.owner;
  j["status"] = cast(string) a.status;
  j["adaptationEnabled"] = a.adaptationEnabled;
  j["personalizationEnabled"] = a.personalizationEnabled;
  j["validFrom"] = textOrNull(isoDateText(a.validFrom));
  j["validTo"] = textOrNull(isoDateText(a.validTo));
  j["served"] = f.served;
  j["activeVersionId"] = textOrNull(f.activeVersionId);
  j["activeVersionNumber"] = f.activeVersionNumber;
  j["draftVersionId"] = textOrNull(f.draftVersionId);
  j["hasDraft"] = f.draftVersionId.length > 0;
  j["changeCount"] = f.changes;
  j["variantCount"] = f.variants;
  j["versionCount"] = f.versions;
  j["personalizationCount"] = f.personalizations;
  return j;
}

/// Content of CUSTOMER layer versions other than the draft is read only.
private bool editableIn(FlexLayer layer, const VersionFacts v) {
  return layer != FlexLayer.customer || v.status == cast(string) FlexVersionStatus.draft;
}

Json changeRow(const FlexChange c, string applicationName, const VersionFacts v) {
  auto j = auditRow(c);
  j["applicationId"] = c.applicationId.value;
  j["applicationName"] = applicationName;
  j["layer"] = cast(string) c.layer;
  j["changeType"] = c.changeType;
  j["selector"] = c.selector;
  j["controlType"] = c.controlType;
  j["content"] = c.content;
  list(j, "dependentSelectors", c.dependentSelectors);
  j["versionId"] = textOrNull(c.versionId.value);
  j["versionNumber"] = v.number;
  j["versionStatus"] = textOrNull(v.status);
  j["userId"] = textOrNull(c.userId);
  j["editable"] = editableIn(c.layer, v);
  return j;
}

Json variantRow(const FlexVariant x, string applicationName, const VersionFacts v) {
  auto j = auditRow(x);
  j["applicationId"] = x.applicationId.value;
  j["applicationName"] = applicationName;
  j["persistencyKey"] = x.persistencyKey;
  j["variantType"] = cast(string) x.variantType;
  j["name"] = x.name;
  j["content"] = x.content;
  j["layer"] = cast(string) x.layer;
  j["visibility"] = cast(string) x.visibility;
  j["isDefault"] = x.isDefault;
  j["executeOnSelect"] = x.executeOnSelect;
  j["versionId"] = textOrNull(x.versionId.value);
  j["versionStatus"] = textOrNull(v.status);
  j["userId"] = textOrNull(x.userId);
  j["editable"] = editableIn(x.layer, v);
  return j;
}

Json versionRow(const FlexVersion v, string applicationName, long changes, long variants) {
  auto j = auditRow(v);
  j["applicationId"] = v.applicationId.value;
  j["applicationName"] = applicationName;
  j["versionNumber"] = v.versionNumber;
  j["title"] = v.title.length ? v.title : versionLabel(v);
  j["description"] = v.description;
  j["status"] = cast(string) v.status;
  j["basedOnVersionId"] = textOrNull(v.basedOnVersionId.value);
  j["activatedAt"] = isoTime(v.activatedAt);
  j["activatedBy"] = textOrNull(v.activatedBy);
  j["changeCount"] = changes;
  j["variantCount"] = variants;
  return j;
}

Json personalizationRow(const FlexPersonalization p, string applicationName) {
  auto j = auditRow(p);
  j["applicationId"] = p.applicationId.value;
  j["applicationName"] = applicationName;
  j["userId"] = p.userId;
  j["controlId"] = p.controlId;
  j["scope"] = cast(string) p.scope_;
  j["aspect"] = p.aspect;
  j["content"] = p.content;
  return j;
}

// ── flex data ─────────────────────────────────────────────────────────────

/// The flex data in the style of the SAPUI5 flexibility services
/// (/flex/data/<reference>): change and variant files in apply order plus
/// the personalization of the user.
Json flexDataJson(const FlexData d) @trusted {
  auto app = d.application.id.value;
  auto ns = "apps/" ~ app ~ "/changes/";
  auto j = Json.emptyObject;
  j["applicationId"] = app;
  j["available"] = d.available;
  j["versionId"] = textOrNull(d.served.id.value);
  j["versionNumber"] = d.served.versionNumber;
  j["draft"] = d.draft;
  j["etag"] = d.etag;
  j["user"] = d.user;
  auto changes = Json.emptyArray;
  foreach (c; d.changes) {
    auto f = Json.emptyObject;
    f["fileName"] = c.id.value;
    f["fileType"] = "change";
    f["reference"] = app;
    f["namespace"] = ns;
    f["layer"] = cast(string) c.layer;
    f["changeType"] = c.changeType;
    auto selector = Json.emptyObject;
    selector["id"] = c.selector;
    selector["idIsLocal"] = false;
    if (c.controlType.length)
      selector["type"] = c.controlType;
    f["selector"] = selector;
    auto dependent = Json.emptyArray;
    foreach (s; c.dependentSelectors)
      dependent ~= Json(["id": Json(s), "idIsLocal": Json(false)]);
    f["dependentSelector"] = dependent;
    f["content"] = contentJson(c.content);
    f["creation"] = isoTimeText(c.createdAt);
    f["support"] = Json(["user": Json(c.createdBy.value), "generator": Json("uim-ui-flexibility")]);
    changes ~= f;
  }
  j["changes"] = changes;
  auto variants = Json.emptyArray;
  foreach (v; d.variants) {
    auto f = Json.emptyObject;
    f["fileName"] = v.id.value;
    f["fileType"] = "variant";
    f["reference"] = app;
    f["namespace"] = ns;
    f["layer"] = cast(string) v.layer;
    f["variantManagementReference"] = v.persistencyKey;
    f["variantType"] = cast(string) v.variantType;
    f["texts"] = Json(["variantName": Json(["value": Json(v.name), "type": Json("XFLD")])]);
    f["visibility"] = cast(string) v.visibility;
    f["isDefault"] = v.isDefault;
    f["executeOnSelection"] = v.executeOnSelect;
    f["author"] = v.layer == FlexLayer.user ? v.userId : v.createdBy.value;
    f["content"] = contentJson(v.content);
    f["creation"] = isoTimeText(v.createdAt);
    variants ~= f;
  }
  j["variants"] = variants;
  auto personal = Json.emptyArray;
  foreach (p; d.personalizations) {
    auto f = Json.emptyObject;
    f["id"] = p.id.value;
    f["controlId"] = p.controlId;
    f["aspect"] = p.aspect;
    f["scope"] = cast(string) p.scope_;
    f["content"] = contentJson(p.content);
    f["changedAt"] = isoTimeText(p.updatedAt);
    personal ~= f;
  }
  j["personalization"] = personal;
  return j;
}

/// The result of the LoadFlexData action (payload as JSON text).
Json flexDataRow(const FlexData d) @trusted {
  auto j = Json.emptyObject;
  j["applicationId"] = d.application.id.value;
  j["available"] = d.available;
  j["versionId"] = textOrNull(d.served.id.value);
  j["versionNumber"] = d.served.versionNumber;
  j["draft"] = d.draft;
  j["etag"] = d.etag;
  j["changeCount"] = d.changes.length;
  j["variantCount"] = d.variants.length;
  j["personalizationCount"] = d.personalizations.length;
  j["payload"] = flexDataJson(d).toPrettyString;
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

Json statisticsRow(const FlxStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!FlxStatistics) {
    static if (name == "tenantId")
      j[name] = s.tenantId.value;
    else
      j[name] = __traits(getMember, s, name);
  }
  return j;
}

// ── results ───────────────────────────────────────────────────────────────

Json resultRow(R)(const R r) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!R)
    j[name] = __traits(getMember, r, name);
  return j;
}

///
unittest {
  UserAccount u;
  u.passwordHash = "pbkdf2-sha256$1$x$y";
  u.roles = ["Viewer"];
  auto ur = userRow(u, ["Read"], 0);
  assert(!ur.toString.canFind("pbkdf2") && ur["rolesText"].get!string == "Viewer" && ur["scopes"].length == 1);
  FlexChange c;
  c.layer = FlexLayer.customer;
  c.content = `{"newText":"x"}`;
  assert(!changeRow(c, "", VersionFacts("active", 1))["editable"].get!bool);
  assert(changeRow(c, "", VersionFacts("draft", 0))["editable"].get!bool);
  assert(resultRow(DiscardResult("v", 2, 1))["changes"].get!long == 2);
  FlexData d;
  d.application.id = FlexApplicationId("sales");
  d.changes = [c];
  auto fd = flexDataJson(d);
  assert(fd["changes"][0]["content"]["newText"].get!string == "x" && fd["changes"][0]["namespace"].get!string == "apps/sales/changes/");
}
