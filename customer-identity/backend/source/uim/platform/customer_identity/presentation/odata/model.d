/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The EDM model of the service — the single description that drives the
/// OData v4 endpoint ($metadata incl. Fiori UI annotations), the REST API,
/// the CLI and the GtkD GUI.
///
/// Entity set scopes (read / write): catalogs, commands, input sets,
/// schedules and triggers Read / Design; executions Read / Configure
/// (delete only: actions start them); service accounts Read / Configure;
/// users, roles, the audit log and the tenants Admin. Running commands,
/// approvals, cancelling, retrying, publishing events and pausing
/// schedules (Execute), copying, export and import (Design), the built-in
/// catalog, secrets, demo content and housekeeping (Configure) are
/// actions. Counts, names of referenced objects and progress are computed.
/// Times are Edm.DateTimeOffset; lists are string collections; definitions
/// are JSON texts. Passwords and secret hashes are never returned.
module uim.platform.customer_identity.presentation.odata.model;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.customeridentity";

/// Audit properties (all computed).
private ODataEntitySetDef audited(ODataEntitySetDef set) {
  return set.property("tenantId", Edm.string_, "Tenant")
    .property("createdAt", Edm.dateTimeOffset, "Created At")
    .property("createdBy", Edm.string_, "Created By")
    .property("updatedAt", Edm.dateTimeOffset, "Changed At")
    .property("updatedBy", Edm.string_, "Changed By")
    .computed("tenantId", "createdAt", "createdBy", "updatedAt", "updatedBy");
}

/// A list valued attribute and its computed text form ("tags" + "tagsText").
private ODataEntitySetDef listed(ODataEntitySetDef set, string name, string label) {
  return set.collection(name, Edm.string_, label).property(name ~ "Text", Edm.string_, label).computed(name ~ "Text");
}

ODataServiceModel customerIdentityModel() {
  auto m = new ODataServiceModel(odataNamespace, "CustomerIdentityService", "Customer Identity");

  // ── content ─────────────────────────────────────────────────────────────
  audited(listed(m.entitySet("Catalogs", "Catalog")
      .property("id", Edm.string_, "Catalog", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("version", Edm.string_, "Version"), "labels", "Labels")
      .property("builtIn", Edm.boolean, "Built-in")
      .property("commandCount", Edm.int32, "Commands")
      .computed("builtIn", "commandCount"))
    .writable()
    .titled("Catalog", "Catalogs", "name", "description")
    .columns("name", "version", "labelsText", "builtIn", "commandCount")
    .filters("builtIn")
    .scopes(readScope, designScope);

  audited(listed(m.entitySet("Commands", "Command")
      .property("id", Edm.string_, "Command", false)
      .property("catalogId", Edm.string_, "Catalog", false)
      .property("catalogName", Edm.string_, "Catalog Name")
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("version", Edm.string_, "Version")
      .property("parameters", Edm.string_, "Parameters")
      .property("steps", Edm.string_, "Steps")
      .property("outputs", Edm.string_, "Outputs")
      .property("timeoutSeconds", Edm.int32, "Timeout (s)"), "labels", "Labels")
      .property("deprecated", Edm.boolean, "Deprecated")
      .property("builtIn", Edm.boolean, "Built-in")
      .property("parametersText", Edm.string_, "Inputs")
      .property("stepsText", Edm.string_, "Step Sequence")
      .property("stepCount", Edm.int32, "Step Count")
      .property("hasApproval", Edm.boolean, "Needs Approval")
      .property("executionCount", Edm.int32, "Executions")
      .property("lastExecutionId", Edm.string_, "Last Execution")
      .property("lastExecutionStatus", Edm.string_, "Last Status")
      .property("lastExecutionAt", Edm.dateTimeOffset, "Last Run")
      .computed("catalogName", "builtIn", "parametersText", "stepsText", "stepCount", "hasApproval",
        "executionCount", "lastExecutionId", "lastExecutionStatus", "lastExecutionAt"))
    .writable()
    .titled("Command", "Commands", "name", "catalogName")
    .columns("name", "catalogName", "version", "stepsText", "hasApproval", "lastExecutionStatus", "lastExecutionAt")
    .filters("catalogId", "builtIn", "deprecated", "hasApproval")
    .scopes(readScope, designScope);

  audited(listed(listed(m.entitySet("InputSets", "InputSet")
      .property("id", Edm.string_, "Input Set", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("commandId", Edm.string_, "Command", false)
      .property("commandName", Edm.string_, "Command Name"), "values", "Values"), "sensitiveKeys", "Sensitive Keys")
      .computed("commandName"))
    .writable()
    .titled("Input Set", "Input Sets", "name", "commandName")
    .columns("name", "commandName", "valuesText", "sensitiveKeysText")
    .filters("commandId")
    .scopes(readScope, designScope);

  // ── operation ───────────────────────────────────────────────────────────
  audited(listed(listed(m.entitySet("Executions", "Execution")
      .property("id", Edm.string_, "Execution", false)
      .property("commandId", Edm.string_, "Command")
      .property("commandName", Edm.string_, "Command Name")
      .property("catalogId", Edm.string_, "Catalog")
      .property("commandVersion", Edm.string_, "Version")
      .property("status", Edm.string_, "Status")
      .property("trigger", Edm.string_, "Started By (Kind)"), "input", "Input"), "outputs", "Outputs")
      .property("stepRuns", Edm.string_, "Steps")
      .property("currentStep", Edm.int32, "Current Step")
      .property("waitingStep", Edm.string_, "Waiting Step")
      .property("progress", Edm.int32, "Progress (%)")
      .property("message", Edm.string_, "Message")
      .property("startedAt", Edm.dateTimeOffset, "Started")
      .property("finishedAt", Edm.dateTimeOffset, "Finished")
      .property("deadline", Edm.dateTimeOffset, "Deadline")
      .property("durationMs", Edm.int32, "Duration (ms)")
      .property("startedBy", Edm.string_, "Started By")
      .property("inputSetId", Edm.string_, "Input Set")
      .property("scheduleId", Edm.string_, "Schedule")
      .property("triggerId", Edm.string_, "Trigger")
      .property("retryOf", Edm.string_, "Retry Of")
      .property("note", Edm.string_, "Note")
      .computed("commandName", "waitingStep", "progress", "durationMs", "startedBy"))
    .writable(false, false, true)
    .titled("Execution", "Executions", "commandName", "status")
    .columns("startedAt", "commandName", "status", "trigger", "startedBy", "durationMs", "message")
    .filters("commandId", "status", "trigger", "startedBy", "scheduleId", "triggerId")
    .scopes(readScope, configureScope);

  audited(listed(m.entitySet("Schedules", "Schedule")
      .property("id", Edm.string_, "Schedule", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("commandId", Edm.string_, "Command", false)
      .property("commandName", Edm.string_, "Command Name")
      .property("inputSetId", Edm.string_, "Input Set"), "input", "Input")
      .property("kind", Edm.string_, "Kind")
      .property("cron", Edm.string_, "Cron")
      .property("runAt", Edm.string_, "Run At")
      .property("status", Edm.string_, "Status")
      .property("nextRunAt", Edm.dateTimeOffset, "Next Run")
      .property("lastRunAt", Edm.dateTimeOffset, "Last Run")
      .property("lastExecutionId", Edm.string_, "Last Execution")
      .property("lastStatus", Edm.string_, "Last Status")
      .property("runs", Edm.int32, "Runs")
      .computed("commandName", "status", "nextRunAt", "lastRunAt", "lastExecutionId", "lastStatus", "runs"))
    .writable()
    .titled("Schedule", "Schedules", "name", "commandName")
    .columns("name", "commandName", "kind", "cron", "status", "nextRunAt", "lastStatus")
    .filters("commandId", "kind", "status")
    .scopes(readScope, designScope);

  audited(listed(m.entitySet("Triggers", "Trigger")
      .property("id", Edm.string_, "Trigger", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("eventType", Edm.string_, "Event Type", false)
      .property("source", Edm.string_, "Source")
      .property("condition", Edm.string_, "Condition")
      .property("commandId", Edm.string_, "Command", false)
      .property("commandName", Edm.string_, "Command Name")
      .property("inputSetId", Edm.string_, "Input Set"), "inputMapping", "Input Mapping")
      .property("active", Edm.boolean, "Active")
      .property("fired", Edm.int32, "Fired")
      .property("lastFiredAt", Edm.dateTimeOffset, "Last Fired")
      .property("lastExecutionId", Edm.string_, "Last Execution")
      .computed("commandName", "fired", "lastFiredAt", "lastExecutionId"))
    .writable()
    .titled("Trigger", "Triggers", "name", "eventType")
    .columns("name", "eventType", "commandName", "active", "fired", "lastFiredAt")
    .filters("commandId", "active", "eventType")
    .scopes(readScope, designScope);

  audited(listed(m.entitySet("ServiceAccounts", "ServiceAccount")
      .property("id", Edm.string_, "Client ID", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description"), "scopes", "Scopes")
      .property("status", Edm.string_, "Status")
      .property("expiresAt", Edm.string_, "Expires")
      .property("secretHint", Edm.string_, "Secret")
      .property("secretCreatedAt", Edm.dateTimeOffset, "Secret Created")
      .property("lastUsedAt", Edm.dateTimeOffset, "Last Used")
      .property("usable", Edm.boolean, "Usable")
      .property("secret", Edm.string_, "New Secret")
      .computed("secretHint", "secretCreatedAt", "lastUsedAt", "usable", "secret"))
    .writable()
    .titled("Service Account", "Service Accounts", "name", "id")
    .columns("id", "name", "scopesText", "status", "expiresAt", "lastUsedAt")
    .filters("status")
    .scopes(readScope, configureScope);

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
      .property("maxCommands", Edm.int32, "Max. Commands")
      .property("maxExecutionsPerDay", Edm.int32, "Max. Executions / Day")
      .property("maxSchedules", Edm.int32, "Max. Schedules")
      .property("commandQuota", Edm.int32, "Command Quota")
      .property("executionQuota", Edm.int32, "Execution Quota")
      .property("scheduleQuota", Edm.int32, "Schedule Quota")
      .property("commands", Edm.int32, "Commands")
      .property("executions", Edm.int32, "Executions")
      .property("users", Edm.int32, "Users")
      .computed("commandQuota", "executionQuota", "scheduleQuota", "commands", "executions", "users"))
    .writable()
    .titled("Tenant", "Tenants", "name", "id")
    .columns("id", "name", "plan", "status", "commands", "executions", "users", "adminUser")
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
  stats.titled("Statistics", "Statistics", "tenantId").scopes(readScope, configureScope);

  // ── result types ────────────────────────────────────────────────────────
  m.complexType("PurgeResult").property("entries", Edm.int32, "Entries");
  auto housekeeping = m.complexType("HousekeepingResult");
  foreach (name; housekeepingResultNames)
    housekeeping.property(name, Edm.int32);
  auto seed = m.complexType("SeedResult");
  foreach (name; seedResultNames)
    seed.property(name, Edm.int32);
  m.complexType("CatalogResult").property("commands", Edm.int32, "Commands");
  m.complexType("ContentResult").property("content", Edm.string_, "Content");
  m.complexType("EventResult").property("executions", Edm.int32, "Executions")
    .property("executionIds", Edm.string_, "Execution IDs");

  // ── actions ─────────────────────────────────────────────────────────────
  m.action("ExecuteCommand", "Execution").parameter("commandId", Edm.string_, false).parameter("inputSetId")
    .parameter("input").parameter("note").labelled("Execute").requires(executeScope);
  m.action("DecideExecution", "Execution").parameter("id", Edm.string_, false)
    .parameter("decision", Edm.string_, false).parameter("note").labelled("Approve / Reject").requires(executeScope);
  m.action("CancelExecution", "Execution").parameter("id", Edm.string_, false).parameter("note")
    .labelled("Cancel").requires(executeScope);
  m.action("RetryExecution", "Execution").parameter("id", Edm.string_, false).labelled("Retry")
    .requires(executeScope);
  m.action("PublishEvent", "EventResult").parameter("eventType", Edm.string_, false).parameter("source")
    .parameter("data").labelled("Publish Event").requires(executeScope);
  m.action("CopyCommand", "Command").parameter("id", Edm.string_, false).parameter("newId").parameter("catalogId")
    .labelled("Copy").requires(designScope);
  m.action("ExportCatalog", "ContentResult").parameter("id", Edm.string_, false).labelled("Export")
    .requires(designScope);
  m.action("ImportCatalog", "Catalog").parameter("content", Edm.string_, false).labelled("Import")
    .requires(designScope);
  m.action("PauseSchedule", "Schedule").parameter("id", Edm.string_, false).labelled("Pause").requires(executeScope);
  m.action("ResumeSchedule", "Schedule").parameter("id", Edm.string_, false).labelled("Resume")
    .requires(executeScope);
  m.action("RotateSecret", "ServiceAccount").parameter("id", Edm.string_, false).labelled("New Secret")
    .requires(configureScope);
  m.action("LoadBuiltInCatalog", "CatalogResult").labelled("Load Built-in Catalog").requires(configureScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Run Housekeeping").requires(configureScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(configureScope);
  return m;
}

/// Members of the result types (API names).
enum string[] seedResultNames = ["catalogs", "commands", "inputSets", "executions", "schedules", "triggers", "accounts"];
enum string[] housekeepingResultNames = ["logEntries", "timedOutExecutions", "scheduledRuns", "purgedExecutions"];
/// "runningJobs" → "Running Jobs", "logEntriesLast24h" → "Log Entries (24 h)",
/// "ratePercent" → "Rate (%)"
string statisticLabel(string name) {
  import std.uni : isUpper, toUpper;

  string suffix;
  foreach (unit, text; ["Last24h": " (24 h)", "Kb": " (KB)", "Mb": " (MB)", "Ms": " (ms)", "Percent": " (%)"])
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

  auto m = customerIdentityModel();
  m.validate();
  assert(m.has("Executions") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(m.find("Commands").propertyOf("stepsText").computed && !m.find("Commands").propertyOf("steps").computed);
  assert(m.find("ServiceAccounts").propertyOf("secret").computed);
  assert(m.findAction("ExecuteCommand").returnEdmType == "uim.customeridentity.Execution");
  assert(statisticLabel("executionsLast24h") == "Executions (24 h)" && statisticLabel("successRatePercent") == "Success Rate (%)");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
