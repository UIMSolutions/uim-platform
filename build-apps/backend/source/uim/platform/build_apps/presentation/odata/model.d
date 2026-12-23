/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API
/// and the CLI.
///
/// Entity set scopes (read / write): applications, their content and the
/// components Read / Design (plus the role in the project, see
/// ports.usecases.design); builds Read / Design (created by the action
/// StartBuild, which needs Build); users, roles, the audit log and the tenants
/// Admin. Passwords and credentials are write-only; computed values are marked
/// as such. JSON documents are texts, times Edm.DateTimeOffset.
module uim.platform.build_apps.presentation.odata.model;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.buildapps";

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

ODataServiceModel buildAppsModel() {
  auto m = new ODataServiceModel(odataNamespace, "BuildAppsService", "Build Apps");
  // ── design ──────────────────────────────────────────────────────────────
  audited(listed(m.entitySet("Applications", "Application")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("appType", Edm.string_, "Type")
      .property("status", Edm.string_, "Status")
      .property("version", Edm.string_, "Version")
      .property("iconUrl", Edm.string_, "Icon")
      .property("themeConfig", Edm.string_, "Theme (JSON)")
      .property("globalVariables", Edm.string_, "Global Variables (JSON)")
      .property("defaultLanguage", Edm.string_, "Default Language"), "supportedLanguages", "Languages")
      .property("owner", Edm.string_, "Owner")
      .property("buildState", Edm.string_, "Build State")
      .property("lastBuildId", Edm.string_, "Last Build")
      .property("lastBuildAt", Edm.dateTimeOffset, "Last Built")
      .property("errors", Edm.int32, "Errors")
      .property("warnings", Edm.int32, "Warnings")
      .property("builds", Edm.int32, "Builds")
      .property("pages", Edm.int32, "Pages")
      .property("myRole", Edm.string_, "My Role")
      .property("canEdit", Edm.boolean, "May Edit")
      .property("canBuild", Edm.boolean, "May Build")
      .property("canManage", Edm.boolean, "May Manage Members")
      .computed("buildState", "lastBuildId", "lastBuildAt", "errors", "warnings", "builds", "pages", "myRole", "canEdit",
        "canBuild", "canManage"))
    .writable()
    .titled("Application", "Applications", "name", "description")
    .columns("name", "appType", "status", "version", "buildState", "owner", "updatedAt")
    .filters("appType", "status", "buildState", "owner")
    .scopes(readScope, designScope);
  audited(m.entitySet("Pages", "Page")
      .property("id", Edm.string_, "ID", false)
      .property("applicationId", Edm.string_, "Application")
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("pageType", Edm.string_, "Type")
      .property("route", Edm.string_, "Route")
      .property("layoutConfig", Edm.string_, "Layout (JSON)")
      .property("componentTree", Edm.string_, "Component Tree (JSON)")
      .property("styleOverrides", Edm.string_, "Styles (JSON)")
      .property("pageVariables", Edm.string_, "Variables (JSON)")
      .property("sortOrder", Edm.int32, "Order")
      .property("isStartPage", Edm.boolean, "Start Page")
      .property("componentCount", Edm.int32, "Components")
      .property("applicationName", Edm.string_, "Application Name")
      .computed("componentCount", "applicationName"))
    .writable()
    .titled("Page", "Pages", "name", "route")
    .columns("sortOrder", "name", "route", "pageType", "isStartPage", "componentCount")
    .filters("applicationId", "pageType", "isStartPage")
    .scopes(readScope, designScope);
  audited(m.entitySet("Components", "Component")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("category", Edm.string_, "Category")
      .property("status", Edm.string_, "Status")
      .property("version", Edm.string_, "Version")
      .property("properties", Edm.string_, "Properties (JSON)")
      .property("styleProperties", Edm.string_, "Styles (JSON)")
      .property("eventBindings", Edm.string_, "Event Bindings (JSON)")
      .property("dataBindings", Edm.string_, "Data Bindings (JSON)")
      .property("childComponents", Edm.string_, "Child Components (JSON)")
      .property("iconUrl", Edm.string_, "Icon")
      .property("previewUrl", Edm.string_, "Preview")
      .property("usedBy", Edm.int32, "Used by Pages")
      .computed("usedBy"))
    .writable()
    .titled("UI Component", "UI Components", "name", "description")
    .columns("name", "category", "status", "version", "usedBy")
    .filters("category", "status")
    .scopes(readScope, designScope);
  audited(m.entitySet("DataEntities", "DataEntity")
      .property("id", Edm.string_, "ID", false)
      .property("applicationId", Edm.string_, "Application")
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("status", Edm.string_, "Status")
      .property("fields", Edm.string_, "Fields (JSON)")
      .property("primaryKey", Edm.string_, "Primary Key")
      .property("indexes", Edm.string_, "Indexes (JSON)")
      .property("validationRules", Edm.string_, "Validation Rules (JSON)")
      .property("defaultValues", Edm.string_, "Default Values (JSON)")
      .property("relations", Edm.string_, "Relations (JSON)")
      .property("fieldCount", Edm.int32, "Fields")
      .property("applicationName", Edm.string_, "Application Name")
      .computed("fieldCount", "applicationName"))
    .writable()
    .titled("Data Entity", "Data Entities", "name", "description")
    .columns("name", "status", "primaryKey", "fieldCount")
    .filters("applicationId", "status")
    .scopes(readScope, designScope);
  audited(m.entitySet("Connections", "Connection")
      .property("id", Edm.string_, "ID", false)
      .property("applicationId", Edm.string_, "Application")
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("connectionType", Edm.string_, "Type")
      .property("status", Edm.string_, "Status")
      .property("authMethod", Edm.string_, "Authentication")
      .property("baseUrl", Edm.string_, "Base URL")
      .property("basePath", Edm.string_, "Base Path")
      .property("credentials", Edm.string_, "Credentials")
      .property("hasCredentials", Edm.boolean, "Credentials Stored")
      .property("headers", Edm.string_, "Headers (JSON)")
      .property("queryParams", Edm.string_, "Query Parameters (JSON)")
      .property("responseMapping", Edm.string_, "Response Mapping (JSON)")
      .property("destinationName", Edm.string_, "Destination")
      .property("complete", Edm.boolean, "Complete")
      .property("applicationName", Edm.string_, "Application Name")
      .computed("hasCredentials", "complete", "applicationName"))
    .writable()
    .titled("Data Connection", "Data Connections", "name", "description")
    .columns("name", "connectionType", "status", "authMethod", "baseUrl", "complete")
    .filters("applicationId", "connectionType", "status")
    .scopes(readScope, designScope);
  audited(m.entitySet("Flows", "Flow")
      .property("id", Edm.string_, "ID", false)
      .property("applicationId", Edm.string_, "Application")
      .property("pageId", Edm.string_, "Page")
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("trigger", Edm.string_, "Trigger")
      .property("status", Edm.string_, "Status")
      .property("triggerConfig", Edm.string_, "Trigger Configuration (JSON)")
      .property("nodes", Edm.string_, "Nodes (JSON)")
      .property("connections", Edm.string_, "Connections (JSON)")
      .property("variables", Edm.string_, "Variables (JSON)")
      .property("errorHandler", Edm.string_, "Error Handler (JSON)")
      .property("nodeCount", Edm.int32, "Nodes")
      .property("applicationName", Edm.string_, "Application Name")
      .computed("nodeCount", "applicationName"))
    .writable()
    .titled("Logic Flow", "Logic Flows", "name", "description")
    .columns("name", "trigger", "status", "nodeCount")
    .filters("applicationId", "pageId", "trigger", "status")
    .scopes(readScope, designScope);
  audited(listed(m.entitySet("Members", "Member")
      .property("id", Edm.string_, "ID", false)
      .property("applicationId", Edm.string_, "Application")
      .property("userId", Edm.string_, "User")
      .property("displayName", Edm.string_, "Name")
      .property("email", Edm.string_, "E-Mail")
      .property("role", Edm.string_, "Role")
      .property("status", Edm.string_, "Status"), "permissions", "Permissions")
      .property("invitedAt", Edm.dateTimeOffset, "Invited")
      .property("joinedAt", Edm.dateTimeOffset, "Joined")
      .property("applicationName", Edm.string_, "Application Name")
      .computed("invitedAt", "joinedAt", "applicationName"))
    .writable()
    .titled("Project Member", "Project Members", "userId", "displayName")
    .columns("userId", "displayName", "role", "status", "joinedAt")
    .filters("applicationId", "userId", "role", "status")
    .scopes(readScope, designScope);
  audited(m.entitySet("Builds", "Build")
      .property("id", Edm.string_, "ID", false)
      .property("applicationId", Edm.string_, "Application")
      .property("applicationName", Edm.string_, "Application Name")
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("buildTarget", Edm.string_, "Target")
      .property("buildStatus", Edm.string_, "Status")
      .property("deployStatus", Edm.string_, "Deployment")
      .property("version", Edm.string_, "Version")
      .property("buildLog", Edm.string_, "Log")
      .property("findings", Edm.string_, "Findings (JSON)")
      .property("buildConfig", Edm.string_, "Configuration (JSON)")
      .property("artifactBytes", Edm.int32, "Bundle Size")
      .property("deployUrl", Edm.string_, "Address")
      .property("startedAt", Edm.dateTimeOffset, "Started")
      .property("finishedAt", Edm.dateTimeOffset, "Finished")
      .property("durationMicros", Edm.int32, "Duration (µs)")
      .property("lastDeployAt", Edm.dateTimeOffset, "Deployed")
      .property("errors", Edm.int32, "Errors")
      .property("warnings", Edm.int32, "Warnings"))
    .writable(false, false, true)
    .titled("Build", "Builds", "name", "buildStatus")
    .columns("startedAt", "applicationName", "version", "buildTarget", "buildStatus", "deployStatus", "errors", "warnings")
    .filters("applicationId", "buildTarget", "buildStatus", "deployStatus")
    .scopes(readScope, designScope);
  // ── multi tenancy ───────────────────────────────────────────────────────
  audited(m.entitySet("Tenants", "Tenant")
      .property("id", Edm.string_, "Tenant", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("plan", Edm.string_, "Plan")
      .property("status", Edm.string_, "Status")
      .property("adminUser", Edm.string_, "Administrator")
      .property("adminPassword", Edm.string_, "Administrator Password")
      .property("contactEmail", Edm.string_, "Contact E-Mail")
      .property("maxApplications", Edm.int32, "Max. Applications")
      .property("maxBuildsPerDay", Edm.int32, "Max. Builds per Day")
      .property("maxUsers", Edm.int32, "Max. Users")
      .property("applicationQuota", Edm.int32, "Application Quota")
      .property("buildQuota", Edm.int32, "Build Quota")
      .property("userQuota", Edm.int32, "User Quota")
      .property("applications", Edm.int32, "Applications")
      .property("users", Edm.int32, "Users")
      .computed("applicationQuota", "buildQuota", "userQuota", "applications", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "applications", "users", "adminUser")
    .filters("plan", "status")
    .scopes(adminScope, adminScope);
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
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, designScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("CheckResult").property("valid", Edm.boolean, "Buildable").property("errors", Edm.int32, "Errors")
    .property("warnings", Edm.int32, "Warnings").property("findings", Edm.string_, "Findings (JSON)");
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  // ── actions ─────────────────────────────────────────────────────────────
  m.action("CheckApplication", "CheckResult").parameter("id", Edm.string_, false).labelled("Check").requires(readScope);
  m.action("StartBuild", "Build").parameter("applicationId", Edm.string_, false).parameter("name").parameter("description")
    .parameter("buildTarget").parameter("version").parameter("buildConfig").labelled("Build").requires(buildScope);
  m.action("DeployBuild", "Build").parameter("id", Edm.string_, false).parameter("deployUrl").labelled("Deploy")
    .requires(designScope);
  m.action("WithdrawBuild", "Build").parameter("id", Edm.string_, false).labelled("Withdraw").requires(designScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(designScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(designScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["applications", "components", "builds"];
enum string[] housekeepingResultNames = ["logEntries", "builds"];

/// "buildsLast24h" → "Builds (24 h)", "successRatePercent" → "Success Rate (%)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  foreach (unit, text; ["Last24h": " (24 h)", "Percent": " (%)"])
    if (name.endsWith(unit)) {
      name = name[0 .. $ - unit.length];
      suffix = text;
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

  auto m = buildAppsModel();
  m.validate();
  assert(m.has("Applications") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Applications").propertyOf("buildState").computed && !m.find("Pages").propertyOf("componentTree").computed);
  assert(m.findAction("StartBuild").returnEdmType == "uim.buildapps.Build");
  assert(statisticLabel("buildsLast24h") == "Builds (24 h)" && statisticLabel("successRatePercent") == "Success Rate (%)");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
