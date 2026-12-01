/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API,
/// the CLI and the GtkD GUI.
///
/// Entity set scopes (read / write): the use cases check in addition the
/// scope of the layer (USER → Personalize, CUSTOMER → Adapt, delivered →
/// Manage), the owner of USER layer content and the draft status.
/// Timestamps are Edm.DateTimeOffset; JSON contents are Edm.String; list
/// valued attributes are collections of strings with a computed "…Text"
/// companion for tables.
module uim.platform.ui_flexibility.presentation.odata.model;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.uiflexibility";

/// Audit properties (all computed).
private ODataEntitySetDef audited(ODataEntitySetDef set) {
  return set.property("tenantId", Edm.string_, "Tenant")
    .property("createdAt", Edm.dateTimeOffset, "Created At")
    .property("createdBy", Edm.string_, "Created By")
    .property("updatedAt", Edm.dateTimeOffset, "Changed At")
    .property("updatedBy", Edm.string_, "Changed By")
    .computed("tenantId", "createdAt", "createdBy", "updatedAt", "updatedBy");
}

/// A list valued attribute and its computed text form ("roles" + "rolesText").
private ODataEntitySetDef listed(ODataEntitySetDef set, string name, string label) {
  return set.collection(name, Edm.string_, label).property(name ~ "Text", Edm.string_, label).computed(name ~ "Text");
}

ODataServiceModel flexibilityModel() {
  auto m = new ODataServiceModel(odataNamespace, "UiFlexibilityService", "UI Flexibility");

  // ── flexibility ─────────────────────────────────────────────────────────
  audited(m.entitySet("Applications", "Application")
      .property("id", Edm.string_, "Application ID", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("namespace", Edm.string_, "Namespace")
      .property("appVersion", Edm.string_, "App Version")
      .property("owner", Edm.string_, "Owner")
      .property("status", Edm.string_, "Status")
      .property("adaptationEnabled", Edm.boolean, "Adaptation")
      .property("personalizationEnabled", Edm.boolean, "Personalization")
      .property("validFrom", Edm.string_, "Valid From")
      .property("validTo", Edm.string_, "Valid To")
      .property("served", Edm.boolean, "Served")
      .property("activeVersionId", Edm.string_, "Active Version")
      .property("activeVersionNumber", Edm.int32, "Active Version No.")
      .property("draftVersionId", Edm.string_, "Draft")
      .property("hasDraft", Edm.boolean, "Draft Open")
      .property("changeCount", Edm.int32, "Changes")
      .property("variantCount", Edm.int32, "Variants")
      .property("versionCount", Edm.int32, "Versions")
      .property("personalizationCount", Edm.int32, "Personalizations")
      .computed("served", "activeVersionId", "activeVersionNumber", "draftVersionId", "hasDraft", "changeCount",
        "variantCount", "versionCount", "personalizationCount"))
    .writable()
    .titled("Application", "Applications", "name", "id")
    .columns("name", "id", "status", "activeVersionNumber", "hasDraft", "changeCount", "variantCount")
    .filters("status", "owner", "adaptationEnabled", "personalizationEnabled")
    .scopes(readScope, manageScope);

  audited(listed(m.entitySet("Changes", "Change")
      .property("id", Edm.string_, "Change", false)
      .property("applicationId", Edm.string_, "Application", false)
      .property("applicationName", Edm.string_, "Application Name")
      .property("layer", Edm.string_, "Layer")
      .property("changeType", Edm.string_, "Change Type", false)
      .property("selector", Edm.string_, "Control", false)
      .property("controlType", Edm.string_, "Control Type")
      .property("content", Edm.string_, "Content"), "dependentSelectors", "Dependent Controls")
      .property("versionId", Edm.string_, "Version")
      .property("versionNumber", Edm.int32, "Version No.")
      .property("versionStatus", Edm.string_, "Version Status")
      .property("userId", Edm.string_, "User")
      .property("editable", Edm.boolean, "Editable")
      .computed("applicationName", "versionId", "versionNumber", "versionStatus", "editable")
      .immutableProps("applicationId", "layer", "userId"))
    .writable()
    .titled("Change", "Changes", "changeType", "selector")
    .columns("applicationName", "layer", "changeType", "selector", "versionStatus", "userId", "createdAt")
    .filters("applicationId", "layer", "changeType", "versionId", "versionStatus", "userId")
    .scopes(readScope, personalizeScope);

  audited(m.entitySet("Variants", "Variant")
      .property("id", Edm.string_, "Variant", false)
      .property("applicationId", Edm.string_, "Application", false)
      .property("applicationName", Edm.string_, "Application Name")
      .property("persistencyKey", Edm.string_, "Variant Management", false)
      .property("variantType", Edm.string_, "Type")
      .property("name", Edm.string_, "Name", false)
      .property("content", Edm.string_, "Content")
      .property("layer", Edm.string_, "Layer")
      .property("visibility", Edm.string_, "Visibility")
      .property("isDefault", Edm.boolean, "Default")
      .property("executeOnSelect", Edm.boolean, "Apply Automatically")
      .property("versionId", Edm.string_, "Version")
      .property("versionStatus", Edm.string_, "Version Status")
      .property("userId", Edm.string_, "Owner")
      .property("editable", Edm.boolean, "Editable")
      .computed("applicationName", "versionId", "versionStatus", "editable")
      .immutableProps("applicationId", "persistencyKey", "layer", "userId"))
    .writable()
    .titled("Variant", "Variants", "name", "persistencyKey")
    .columns("name", "applicationName", "persistencyKey", "variantType", "layer", "visibility", "isDefault", "userId")
    .filters("applicationId", "layer", "variantType", "visibility", "versionStatus", "userId")
    .scopes(readScope, personalizeScope);

  audited(m.entitySet("Versions", "Version")
      .property("id", Edm.string_, "Version", false)
      .property("applicationId", Edm.string_, "Application", false)
      .property("applicationName", Edm.string_, "Application Name")
      .property("versionNumber", Edm.int32, "Version No.")
      .property("title", Edm.string_, "Title")
      .property("description", Edm.string_, "Description")
      .property("status", Edm.string_, "Status")
      .property("basedOnVersionId", Edm.string_, "Based On")
      .property("activatedAt", Edm.dateTimeOffset, "Activated At")
      .property("activatedBy", Edm.string_, "Activated By")
      .property("changeCount", Edm.int32, "Changes")
      .property("variantCount", Edm.int32, "Variants")
      .computed("applicationName", "versionNumber", "status", "basedOnVersionId", "activatedAt", "activatedBy",
        "changeCount", "variantCount")
      .immutableProps("applicationId"))
    .writable()
    .titled("Version", "Versions", "title", "status")
    .columns("applicationName", "versionNumber", "title", "status", "changeCount", "variantCount", "activatedAt")
    .filters("applicationId", "status")
    .scopes(readScope, adaptScope);

  audited(m.entitySet("Personalizations", "Personalization")
      .property("id", Edm.string_, "Personalization", false)
      .property("applicationId", Edm.string_, "Application", false)
      .property("applicationName", Edm.string_, "Application Name")
      .property("userId", Edm.string_, "User")
      .property("controlId", Edm.string_, "Control", false)
      .property("scope", Edm.string_, "Scope")
      .property("aspect", Edm.string_, "Aspect")
      .property("content", Edm.string_, "Settings")
      .computed("applicationName")
      .immutableProps("applicationId", "userId", "controlId", "aspect"))
    .writable()
    .titled("Personalization", "Personalizations", "controlId", "aspect")
    .columns("applicationName", "controlId", "aspect", "scope", "userId", "updatedAt")
    .filters("applicationId", "userId", "aspect", "scope")
    .scopes(personalizeScope, personalizeScope);

  // ── identity and access management ──────────────────────────────────────
  audited(listed(listed(m.entitySet("Users", "User")
      .property("id", Edm.string_, "User", false)
      .property("displayName", Edm.string_, "Name")
      .property("email", Edm.string_, "E-Mail")
      .property("language", Edm.string_, "Language")
      .property("password", Edm.string_, "Password"), "roles", "Roles"), "scopes", "Scopes")
      .property("locked", Edm.boolean, "Locked")
      .property("temporarilyLocked", Edm.boolean, "Temporarily Locked")
      .property("failedLogins", Edm.int32, "Failed Logins")
      .property("lastLoginAt", Edm.dateTimeOffset, "Last Login")
      .computed("scopes", "temporarilyLocked", "failedLogins", "lastLoginAt"))
    .writable()
    .titled("User", "Users", "id", "displayName")
    .columns("id", "displayName", "email", "rolesText", "language", "locked", "lastLoginAt")
    .filters("locked", "language")
    .scopes(adminScope, adminScope);

  audited(listed(m.entitySet("Roles", "Role")
      .property("id", Edm.string_, "Role", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description"), "scopes", "Scopes")
      .property("builtIn", Edm.boolean, "Built-in")
      .property("userCount", Edm.int32, "Users")
      .computed("builtIn", "userCount"))
    .writable()
    .titled("Role", "Roles", "name", "description")
    .columns("id", "name", "scopesText", "builtIn", "userCount")
    .filters("builtIn")
    .scopes(adminScope, adminScope);

  audited(m.entitySet("LogEntries", "LogEntry")
      .property("id", Edm.string_, "Entry", false)
      .property("category", Edm.string_, "Category")
      .property("severity", Edm.string_, "Severity")
      .property("eventType", Edm.string_, "Event")
      .property("subject", Edm.string_, "Subject")
      .property("actor", Edm.string_, "User")
      .property("message", Edm.string_, "Message")
      .property("details", Edm.string_, "Details"))
    .writable(false, false, false)
    .titled("Log Entry", "Audit Log", "message", "eventType")
    .columns("createdAt", "severity", "category", "eventType", "actor", "message")
    .filters("category", "severity", "eventType", "actor", "subject")
    .scopes(adminScope, adminScope);

  // ── statistics ──────────────────────────────────────────────────────────
  auto stats = m.singletonSet("Statistics", "Statistic").keyed("tenantId")
    .property("tenantId", Edm.string_, "Tenant", false);
  foreach (name; statisticNames)
    stats.property(name, Edm.int32, statisticLabel(name));
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, manageScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("DiscardResult")
    .property("versionId", Edm.string_, "Version")
    .property("changes", Edm.int32, "Changes")
    .property("variants", Edm.int32, "Variants");
  m.complexType("ResetResult")
    .property("applicationId", Edm.string_, "Application")
    .property("userId", Edm.string_, "User")
    .property("personalizations", Edm.int32, "Personalizations")
    .property("changes", Edm.int32, "Changes")
    .property("variants", Edm.int32, "Variants");
  m.complexType("FlexDataResult")
    .property("applicationId", Edm.string_, "Application")
    .property("available", Edm.boolean, "Available")
    .property("versionId", Edm.string_, "Version")
    .property("versionNumber", Edm.int32, "Version No.")
    .property("draft", Edm.boolean, "Draft")
    .property("etag", Edm.string_, "ETag")
    .property("changeCount", Edm.int32, "Changes")
    .property("variantCount", Edm.int32, "Variants")
    .property("personalizationCount", Edm.int32, "Personalizations")
    .property("payload", Edm.string_, "Flex Data");
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);

  // ── actions ─────────────────────────────────────────────────────────────
  m.action("OpenDraft", "Version").parameter("applicationId", Edm.string_, false).labelled("Open Draft")
    .requires(adaptScope);
  m.action("DiscardDraft", "DiscardResult").parameter("applicationId", Edm.string_, false).labelled("Discard Draft")
    .requires(adaptScope);
  m.action("ActivateVersion", "Version").parameter("id", Edm.string_, false).parameter("title", Edm.string_)
    .labelled("Activate").requires(publishScope);
  m.action("ResetPersonalization", "ResetResult").parameter("applicationId", Edm.string_, false)
    .parameter("userId", Edm.string_).labelled("Reset Personalization").requires(personalizeScope);
  m.action("LoadFlexData", "FlexDataResult").parameter("applicationId", Edm.string_, false)
    .parameter("draft", Edm.boolean).labelled("Flex Data").requires(readScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(manageScope);
  return m;
}

/// Members of SeedResult.
enum string[] seedResultNames = ["applications", "changes", "variants", "versions", "personalizations"];

/// "activeApplications" → "Active Applications", "warningsLast24h" → "Warnings (24 h)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  if (name.endsWith("Last24h")) {
    name = name[0 .. $ - "Last24h".length];
    suffix = " (24 h)";
  }
  string label;
  foreach (i, dchar c; name) {
    if (i == 0)
      label ~= toUpper(c);
    else {
      if (isUpper(c))
        label ~= ' ';
      label ~= c;
    }
  }
  return label ~ suffix;
}

///
unittest {
  import std.traits : FieldNameTuple;

  auto m = flexibilityModel();
  m.validate();
  assert(m.has("Changes") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(!m.find("LogEntries").insertable && m.find("Changes").propertyOf("layer").immutable_);
  assert(m.find("Versions").propertyOf("status").computed);
  assert(m.findAction("ActivateVersion").returnEdmType == "uim.uiflexibility.Version");
  assert(statisticLabel("warningsLast24h") == "Warnings (24 h)" && statisticLabel("activeApplications") == "Active Applications");
  string[] fields;
  static foreach (name; FieldNameTuple!SeedResult)
    fields ~= name;
  assert(fields == seedResultNames, fields.to!string);
}
