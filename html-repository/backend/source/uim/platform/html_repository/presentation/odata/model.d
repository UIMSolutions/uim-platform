/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API
/// and the CLI.
///
/// Entity set scopes (read / write): app hosts and routes Read / Manage
/// (suspending is an action); applications, versions and files Read /
/// Deploy (deploying, archiving and copying are actions); deployments are
/// read only; users, roles, the audit log and the tenants Admin.
/// Passwords are write-only; computed values are marked as such. Times are
/// Edm.DateTimeOffset.
module uim.platform.html_repository.presentation.odata.model;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.htmlrepository";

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

ODataServiceModel htmlRepositoryModel() {
  auto m = new ODataServiceModel(odataNamespace, "HtmlRepositoryService", "HTML5 Application Repository");
  // ── repository ──────────────────────────────────────────────────────────
  audited(listed(m.entitySet("AppHosts", "AppHost")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("plan", Edm.string_, "Plan")
      .property("sizeLimitMb", Edm.int32, "Size Limit (MB)")
      .property("subaccountId", Edm.string_, "Subaccount"), "labels", "Labels")
      .property("status", Edm.string_, "Status")
      .property("statusMessage", Edm.string_, "Status Message")
      .property("apps", Edm.int32, "Applications")
      .property("usedBytes", Edm.int64, "Used (Bytes)")
      .property("usagePercent", Edm.int32, "Usage (%)")
      .computed("status", "statusMessage", "apps", "usedBytes", "usagePercent"))
    .writable()
    .titled("App Host", "App Hosts", "name", "description")
    .columns("name", "plan", "status", "apps", "usagePercent", "sizeLimitMb", "updatedAt")
    .filters("plan", "status")
    .scopes(readScope, manageScope);
  audited(listed(m.entitySet("Apps", "App")
      .property("id", Edm.string_, "ID", false)
      .property("appHostId", Edm.string_, "App Host")
      .property("name", Edm.string_, "Name")
      .property("title", Edm.string_, "Title")
      .property("description", Edm.string_, "Description")
      .property("cloudService", Edm.string_, "Cloud Service")
      .property("visibility", Edm.string_, "Visibility"), "labels", "Labels")
      .property("status", Edm.string_, "Status")
      .property("activeVersionId", Edm.string_, "Active Version ID")
      .property("activeVersionCode", Edm.string_, "Active Version")
      .property("deployedAt", Edm.dateTimeOffset, "Deployed")
      .property("appHostName", Edm.string_, "App Host Name")
      .property("versions", Edm.int32, "Versions")
      .property("latestVersionCode", Edm.string_, "Latest Version")
      .property("storedBytes", Edm.int64, "Stored (Bytes)")
      .property("routes", Edm.int32, "Routes")
      .property("contentPath", Edm.string_, "Content Path")
      .computed("status", "activeVersionId", "activeVersionCode", "deployedAt", "appHostName", "versions",
        "latestVersionCode", "storedBytes", "routes", "contentPath"))
    .writable()
    .titled("Application", "Applications", "title", "name")
    .columns("title", "name", "appHostName", "status", "activeVersionCode", "visibility", "deployedAt")
    .filters("appHostId", "status", "visibility")
    .scopes(readScope, deployScope);
  audited(m.entitySet("AppVersions", "AppVersion")
      .property("id", Edm.string_, "ID", false)
      .property("appId", Edm.string_, "Application")
      .property("versionCode", Edm.string_, "Version")
      .property("description", Edm.string_, "Description")
      .property("entryPoint", Edm.string_, "Entry Point")
      .property("appHostId", Edm.string_, "App Host")
      .property("status", Edm.string_, "Status")
      .property("fileCount", Edm.int32, "Files")
      .property("totalBytes", Edm.int64, "Size (Bytes)")
      .property("activatedAt", Edm.dateTimeOffset, "Activated")
      .property("statusChangedAt", Edm.dateTimeOffset, "Status Changed")
      .property("nextStatuses", Edm.string_, "Next States")
      .property("appName", Edm.string_, "Application Name")
      .property("editable", Edm.boolean, "Editable")
      .computed("appHostId", "status", "fileCount", "totalBytes", "activatedAt", "statusChangedAt", "nextStatuses",
        "appName", "editable"))
    .writable()
    .titled("Version", "Versions", "versionCode", "description")
    .columns("versionCode", "appName", "status", "fileCount", "totalBytes", "activatedAt", "createdAt")
    .filters("appId", "status")
    .scopes(readScope, deployScope);
  audited(m.entitySet("AppFiles", "AppFile")
      .property("id", Edm.string_, "ID", false)
      .property("versionId", Edm.string_, "Version")
      .property("path", Edm.string_, "Path")
      .property("contentType", Edm.string_, "Content Type")
      .property("content", Edm.string_, "Content (Text)")
      .property("appId", Edm.string_, "Application")
      .property("appHostId", Edm.string_, "App Host")
      .property("size", Edm.int64, "Size (Bytes)")
      .property("sha256", Edm.string_, "SHA-256")
      .property("etag", Edm.string_, "ETag")
      .property("name", Edm.string_, "File Name")
      .computed("appId", "appHostId", "size", "sha256", "etag", "name"))
    .writable()
    .titled("File", "Files", "path", "contentType")
    .columns("path", "contentType", "size", "updatedAt")
    .filters("versionId", "appId", "contentType")
    .scopes(readScope, deployScope);
  audited(m.entitySet("AppRoutes", "AppRoute")
      .property("id", Edm.string_, "ID", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("source", Edm.string_, "Source")
      .property("appId", Edm.string_, "Application")
      .property("target", Edm.string_, "Target")
      .property("authenticationType", Edm.string_, "Authentication")
      .property("cacheControl", Edm.string_, "Cache-Control")
      .property("csrfProtection", Edm.boolean, "CSRF Protection")
      .property("priority", Edm.int32, "Priority")
      .property("enabled", Edm.boolean, "Enabled")
      .property("appName", Edm.string_, "Application Name")
      .property("live", Edm.boolean, "Live")
      .computed("appName", "live"))
    .writable()
    .titled("Route", "Routes", "name", "source")
    .columns("source", "name", "appName", "authenticationType", "priority", "enabled", "live")
    .filters("appId", "authenticationType", "enabled")
    .scopes(readScope, manageScope);
  audited(m.entitySet("Deployments", "Deployment")
      .property("id", Edm.string_, "ID", false)
      .property("appId", Edm.string_, "Application")
      .property("appName", Edm.string_, "Application Name")
      .property("versionId", Edm.string_, "Version ID")
      .property("versionCode", Edm.string_, "Version")
      .property("previousVersionId", Edm.string_, "Previous Version ID")
      .property("previousVersionCode", Edm.string_, "Previous Version")
      .property("operation", Edm.string_, "Operation")
      .property("status", Edm.string_, "Status")
      .property("fileCount", Edm.int32, "Files")
      .property("totalBytes", Edm.int64, "Size (Bytes)")
      .property("message", Edm.string_, "Message"))
    .writable(false, false, false)
    .titled("Deployment", "Deployments", "appName", "versionCode")
    .columns("createdAt", "appName", "operation", "versionCode", "previousVersionCode", "status", "createdBy")
    .filters("appId", "operation", "status")
    .scopes(readScope, deployScope);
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
      .property("maxAppHosts", Edm.int32, "Max. App Hosts")
      .property("maxApps", Edm.int32, "Max. Applications")
      .property("maxUsers", Edm.int32, "Max. Users")
      .property("hostQuota", Edm.int32, "App Host Quota")
      .property("appQuota", Edm.int32, "Application Quota")
      .property("userQuota", Edm.int32, "User Quota")
      .property("appHosts", Edm.int32, "App Hosts")
      .property("apps", Edm.int32, "Applications")
      .property("users", Edm.int32, "Users")
      .computed("hostQuota", "appQuota", "userQuota", "appHosts", "apps", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "apps", "users", "adminUser")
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
    stats.property(name, name.endsWith("Bytes") ? Edm.int64 : Edm.int32, statisticLabel(name));
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, manageScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  // ── actions ─────────────────────────────────────────────────────────────
  auto resolution = m.complexType("RouteResolution");
  foreach (name; routeResolutionNames)
    resolution.property(name, name == "found" ? Edm.boolean : Edm.string_);
  auto archive = m.complexType("ArchiveResult");
  foreach (name; archiveResultNames)
    archive.property(name, name == "strippedRoot" ? Edm.string_ : name == "bytes" ? Edm.int64 : Edm.int32);
  m.action("SuspendHost", "AppHost").parameter("id", Edm.string_, false).parameter("reason")
    .labelled("Suspend").requires(manageScope);
  m.action("ResumeHost", "AppHost").parameter("id", Edm.string_, false).labelled("Resume").requires(manageScope);
  m.action("DeployApp", "Deployment").parameter("id", Edm.string_, false).parameter("versionId", Edm.string_, false)
    .parameter("message").labelled("Deploy").requires(deployScope);
  m.action("UndeployApp", "Deployment").parameter("id", Edm.string_, false).parameter("message")
    .labelled("Undeploy").requires(deployScope);
  m.action("ArchiveVersion", "AppVersion").parameter("id", Edm.string_, false).labelled("Archive")
    .requires(deployScope);
  m.action("CopyVersion", "AppVersion").parameter("id", Edm.string_, false)
    .parameter("versionCode", Edm.string_, false).labelled("Copy as New Version").requires(deployScope);
  m.action("ResolveRoute", "RouteResolution").parameter("path", Edm.string_, false).labelled("Test Route")
    .requires(readScope);
  m.action("PurgeContentCache", "PurgeResult").labelled("Purge Content Cache").requires(manageScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(manageScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(manageScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["hosts", "apps", "versions", "files", "routes", "deployments"];
enum string[] housekeepingResultNames = ["logEntries", "versions", "files", "deployments"];
enum string[] routeResolutionNames = ["path", "found", "routeId", "routeName", "appId", "appName", "versionId",
    "versionCode", "filePath", "fileId", "authenticationType", "reason"];
enum string[] archiveResultNames = ["files", "replaced", "bytes", "strippedRoot"];

/// "deploymentsLast24h" → "Deployments (24 h)", "cacheHitPercent" → "Cache Hit (%)"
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

  auto m = htmlRepositoryModel();
  m.validate();
  assert(m.has("Apps") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Apps").propertyOf("status").computed && !m.find("AppRoutes").propertyOf("source").computed);
  assert(m.findAction("DeployApp").returnEdmType == "uim.htmlrepository.Deployment");
  assert(statisticLabel("deploymentsLast24h") == "Deployments (24 h)" && statisticLabel("cacheHitPercent") == "Cache Hit (%)");
  string[] seed, housekeeping, resolution, archive;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  static foreach (name; FieldNameTuple!RouteResolution)
    resolution ~= name;
  static foreach (name; FieldNameTuple!ArchiveResult)
    archive ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
  assert(resolution == routeResolutionNames && archive == archiveResultNames);
}
