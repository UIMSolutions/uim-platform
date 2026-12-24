/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API
/// and the CLI.
///
/// Entity set scopes (read / write): archives Read / Deploy (deleting:
/// Manage); solutions, subscriptions, provided solutions and operations are
/// read only — they change by actions (deploy, update, subscribe, poll,
/// abort: Deploy; undeploy, unsubscribe: Manage); users, roles, the audit
/// log and the tenants Admin.
/// Passwords are write-only; computed values are marked as such. Times are
/// Edm.DateTimeOffset.
module uim.platform.solution_lifecycle.presentation.odata.model;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.solutionlifecycle";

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

ODataServiceModel solutionLifecycleModel() {
  auto m = new ODataServiceModel(odataNamespace, "SolutionLifecycleService", "Solution Lifecycle");
  // ── solution lifecycle ──────────────────────────────────────────────────
  audited(listed(listed(listed(m.entitySet("MtaArchives", "MtaArchive")
      .property("id", Edm.string_, "ID", false)
      .property("fileName", Edm.string_, "File Name")
      .property("mtaId", Edm.string_, "MTA ID")
      .property("mtaVersion", Edm.string_, "Version")
      .property("description", Edm.string_, "Description")
      .property("namespace", Edm.string_, "Namespace")
      .property("fileSizeBytes", Edm.int64, "File Size (Bytes)")
      .property("checksum", Edm.string_, "Checksum")
      .property("descriptor", Edm.string_, "Deployment Descriptor (JSON)"), "targetPlatforms", "Target Platforms"),
      "providedDependencies", "Provided Interfaces"), "requiredDependencies", "Required Services")
      .property("validated", Edm.boolean, "Descriptor Checked")
      .property("modules", Edm.string_, "Modules (JSON)")
      .property("moduleCount", Edm.int32, "Modules")
      .property("solutions", Edm.int32, "Solutions")
      .computed("providedDependencies", "requiredDependencies", "validated", "modules", "moduleCount", "solutions"))
    .writable()
    .titled("MTA Archive", "MTA Archives", "mtaId", "mtaVersion")
    .columns("mtaId", "mtaVersion", "fileName", "fileSizeBytes", "moduleCount", "solutions", "createdAt", "createdBy")
    .filters("mtaId", "namespace", "validated")
    .scopes(readScope, deployScope);

  audited(listed(listed(m.entitySet("Mtas", "Mta")
      .property("id", Edm.string_, "ID", false)
      .property("mtaId", Edm.string_, "MTA ID")
      .property("mtaVersion", Edm.string_, "Version")
      .property("description", Edm.string_, "Description")
      .property("solutionType", Edm.string_, "Type")
      .property("status", Edm.string_, "Status")
      .property("statusMessage", Edm.string_, "Status Message")
      .property("archiveId", Edm.string_, "Archive")
      .property("namespace", Edm.string_, "Namespace")
      .property("spaceId", Edm.string_, "Space")
      .property("extensionDescriptor", Edm.string_, "Extension Descriptor (JSON)")
      .property("modules", Edm.string_, "Modules (JSON)")
      .property("moduleCount", Edm.int32, "Modules"), "providedDependencies", "Provided Interfaces"),
      "requiredDependencies", "Required Services")
      .property("lastOperationId", Edm.string_, "Last Operation")
      .property("deployedAt", Edm.dateTimeOffset, "Deployed")
      .property("busy", Edm.boolean, "Operation Running")
      .property("updateArchiveId", Edm.string_, "Newer Archive")
      .property("updateVersion", Edm.string_, "Available Version")
      .property("subscribers", Edm.int32, "Subscribers"))
    .writable(false, false, false)
    .titled("Solution", "Solutions", "mtaId", "mtaVersion")
    .columns("mtaId", "mtaVersion", "solutionType", "spaceId", "status", "moduleCount", "updateVersion", "deployedAt")
    .filters("mtaId", "status", "solutionType", "spaceId")
    .scopes(readScope, deployScope);

  audited(m.entitySet("MtaOperations", "MtaOperation")
      .property("id", Edm.string_, "ID", false)
      .property("operationType", Edm.string_, "Type")
      .property("status", Edm.string_, "Status")
      .property("solutionId", Edm.string_, "Solution")
      .property("subscriptionId", Edm.string_, "Subscription")
      .property("archiveId", Edm.string_, "Archive")
      .property("mtaId", Edm.string_, "MTA ID")
      .property("mtaVersion", Edm.string_, "Version")
      .property("previousVersion", Edm.string_, "Previous Version")
      .property("extensionDescriptor", Edm.string_, "Extension Descriptor (JSON)")
      .property("progressPercent", Edm.int32, "Progress (%)")
      .property("progressMessage", Edm.string_, "Progress")
      .property("errorMessage", Edm.string_, "Error")
      .property("logText", Edm.string_, "Log")
      .property("active", Edm.boolean, "Active")
      .property("startedAt", Edm.dateTimeOffset, "Started")
      .property("finishedAt", Edm.dateTimeOffset, "Ended")
      .property("durationSeconds", Edm.int64, "Duration (s)"))
    .writable(false, false, false)
    .titled("Operation", "Operations", "mtaId", "operationType")
    .columns("startedAt", "operationType", "mtaId", "mtaVersion", "status", "progressPercent", "createdBy")
    .filters("operationType", "status", "mtaId", "solutionId", "createdBy")
    .scopes(readScope, deployScope);

  audited(m.entitySet("MtaSubscriptions", "MtaSubscription")
      .property("id", Edm.string_, "ID", false)
      .property("mtaId", Edm.string_, "MTA ID")
      .property("mtaVersion", Edm.string_, "Version")
      .property("providerTenantId", Edm.string_, "Provider Tenant")
      .property("providerSpaceId", Edm.string_, "Space of the Provider")
      .property("providerSolutionId", Edm.string_, "Solution of the Provider")
      .property("status", Edm.string_, "Status")
      .property("statusMessage", Edm.string_, "Status Message")
      .property("extensionDescriptor", Edm.string_, "Extension Descriptor (JSON)")
      .property("lastOperationId", Edm.string_, "Last Operation")
      .property("busy", Edm.boolean, "Operation Running")
      .property("subscribedAt", Edm.dateTimeOffset, "Subscribed"))
    .writable(false, false, false)
    .titled("Subscription", "Subscriptions", "mtaId", "providerTenantId")
    .columns("mtaId", "mtaVersion", "providerTenantId", "status", "subscribedAt", "createdBy")
    .filters("mtaId", "status", "providerTenantId")
    .scopes(readScope, deployScope);

  m.entitySet("ProvidedSolutions", "ProvidedSolution")
      .property("id", Edm.string_, "ID", false)
      .property("mtaId", Edm.string_, "MTA ID")
      .property("mtaVersion", Edm.string_, "Version")
      .property("description", Edm.string_, "Description")
      .property("providerTenantId", Edm.string_, "Provider Tenant")
      .property("providerSpaceId", Edm.string_, "Space")
      .property("subscribed", Edm.boolean, "Subscribed")
    .writable(false, false, false)
    .titled("Provided Solution", "Provided Solutions", "mtaId", "providerTenantId")
    .columns("mtaId", "mtaVersion", "providerTenantId", "description", "subscribed")
    .filters("mtaId", "providerTenantId", "subscribed")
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
      .property("maxSolutions", Edm.int32, "Max. Solutions")
      .property("maxSubscriptions", Edm.int32, "Max. Subscriptions")
      .property("maxUsers", Edm.int32, "Max. Users")
      .property("solutionQuota", Edm.int32, "Solution Quota")
      .property("subscriptionQuota", Edm.int32, "Subscription Quota")
      .property("userQuota", Edm.int32, "User Quota")
      .property("solutions", Edm.int32, "Solutions")
      .property("subscriptions", Edm.int32, "Subscriptions")
      .property("users", Edm.int32, "Users")
      .computed("solutionQuota", "subscriptionQuota", "userQuota", "solutions", "subscriptions", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "solutions", "subscriptions", "users", "adminUser")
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
  m.action("DeployMta", "MtaOperation").parameter("archiveId", Edm.string_, false).parameter("solutionType")
    .parameter("spaceId").parameter("extensionDescriptor").labelled("Deploy").requires(deployScope);
  m.action("UpdateMta", "MtaOperation").parameter("id", Edm.string_, false)
    .parameter("archiveId", Edm.string_, false).parameter("extensionDescriptor").labelled("Update").requires(deployScope);
  m.action("UndeployMta", "MtaOperation").parameter("id", Edm.string_, false).labelled("Undeploy").requires(manageScope);
  m.action("PollOperation", "MtaOperation").parameter("id", Edm.string_, false).labelled("Poll").requires(deployScope);
  m.action("AbortOperation", "MtaOperation").parameter("id", Edm.string_, false).labelled("Abort").requires(deployScope);
  m.action("SubscribeMta", "MtaOperation").parameter("providerTenantId", Edm.string_, false)
    .parameter("providerMtaId", Edm.string_, false).parameter("providerSpaceId").parameter("extensionDescriptor")
    .labelled("Subscribe").requires(deployScope);
  m.action("UnsubscribeMta", "MtaOperation").parameter("id", Edm.string_, false).labelled("Unsubscribe")
    .requires(manageScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(manageScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(manageScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["archives", "solutions", "operations"];
enum string[] housekeepingResultNames = ["logEntries", "operations"];

/// "operationsLast24h" → "Operations (24 h)", "successPercent" → "Success (%)"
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

  auto m = solutionLifecycleModel();
  m.validate();
  assert(m.has("MtaArchives") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("MtaArchives").propertyOf("modules").computed && !m.find("MtaArchives").propertyOf("mtaId").computed);
  assert(m.findAction("DeployMta").returnEdmType == "uim.solutionlifecycle.MtaOperation");
  assert(statisticLabel("operationsLast24h") == "Operations (24 h)" && statisticLabel("successPercent") == "Success (%)");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
