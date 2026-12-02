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
/// owner of notebooks, jobs, runs, tables, experiments and models (Develop:
/// own, Operate / Manage: all). Timestamps are Edm.DateTimeOffset; list
/// valued attributes are collections of strings with a computed "…Text"
/// companion for tables. User passwords are write-only.
module uim.platform.responsibility.presentation.odata.model;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

enum string odataNamespace = "uim.responsibility";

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

/// The workspace reference and its computed name.
private ODataEntitySetDef inWorkspace(ODataEntitySetDef set) {
  return set.property("workspaceId", Edm.string_, "Workspace", false)
    .property("workspaceName", Edm.string_, "Workspace Name")
    .computed("workspaceName")
    .immutableProps("workspaceId");
}

ODataServiceModel responsibilityModel() {
  auto m = new ODataServiceModel(odataNamespace, "ResponsibilityService", "Responsibility Platform Service");

  // ── workspaces ──────────────────────────────────────────────────────────
  audited(m.entitySet("Workspaces", "Workspace")
      .property("id", Edm.string_, "Workspace", false)
      .property("name", Edm.string_, "Name", false)
      .property("description", Edm.string_, "Description")
      .property("region", Edm.string_, "Region", false)
      .property("cloudProvider", Edm.string_, "Cloud")
      .property("tier", Edm.string_, "Tier")
      .property("status", Edm.string_, "Status")
      .property("url", Edm.string_, "URL")
      .property("effectiveUrl", Edm.string_, "Workspace URL")
      .property("storageRoot", Edm.string_, "Storage Root")
      .property("credentialId", Edm.string_, "Credential")
      .property("statusChangedAt", Edm.dateTimeOffset, "Status Since")
      .property("clusterCount", Edm.int32, "Clusters")
      .property("runningClusterCount", Edm.int32, "Running Clusters")
      .property("warehouseCount", Edm.int32, "SQL Warehouses")
      .property("notebookCount", Edm.int32, "Notebooks")
      .property("jobCount", Edm.int32, "Jobs")
      .computed("effectiveUrl", "statusChangedAt", "clusterCount", "runningClusterCount", "warehouseCount",
        "notebookCount", "jobCount"))
    .writable()
    .titled("Workspace", "Workspaces", "name", "region")
    .columns("name", "id", "status", "cloudProvider", "region", "tier", "runningClusterCount", "jobCount")
    .filters("status", "cloudProvider", "tier", "region")
    .scopes(readScope, manageScope);

  // ── compute ─────────────────────────────────────────────────────────────
  audited(listed(inWorkspace(m.entitySet("Clusters", "Cluster")
      .property("id", Edm.string_, "Cluster", false)
      .property("name", Edm.string_, "Name", false))
      .property("description", Edm.string_, "Description")
      .property("clusterType", Edm.string_, "Type")
      .property("state", Edm.string_, "State")
      .property("sparkVersion", Edm.string_, "Spark Version")
      .property("nodeType", Edm.string_, "Worker Type")
      .property("driverNodeType", Edm.string_, "Driver Type")
      .property("numWorkers", Edm.int32, "Workers")
      .property("autoscaleEnabled", Edm.boolean, "Autoscaling")
      .property("autoscaleMinWorkers", Edm.int32, "Min. Workers")
      .property("autoscaleMaxWorkers", Edm.int32, "Max. Workers")
      .property("autoTerminationMinutes", Edm.int32, "Auto Termination (min)")
      .property("photonEnabled", Edm.boolean, "Photon"), "tags", "Tags")
      .property("stateMessage", Edm.string_, "State Message")
      .property("startedAt", Edm.dateTimeOffset, "Started At")
      .property("terminatedAt", Edm.dateTimeOffset, "Terminated At")
      .property("lastActivityAt", Edm.dateTimeOffset, "Last Activity")
      .property("activeWorkers", Edm.int32, "Active Workers")
      .property("workersText", Edm.string_, "Size")
      .property("jobCount", Edm.int32, "Jobs")
      .computed("state", "stateMessage", "startedAt", "terminatedAt", "lastActivityAt", "activeWorkers", "workersText",
        "jobCount"))
    .writable()
    .titled("Cluster", "Clusters", "name", "state")
    .columns("name", "workspaceName", "state", "clusterType", "workersText", "sparkVersion", "nodeType")
    .filters("workspaceId", "state", "clusterType", "photonEnabled", "createdBy")
    .scopes(readScope, manageScope);

  audited(listed(inWorkspace(m.entitySet("Warehouses", "Warehouse")
      .property("id", Edm.string_, "SQL Warehouse", false)
      .property("name", Edm.string_, "Name", false))
      .property("description", Edm.string_, "Description")
      .property("warehouseType", Edm.string_, "Type")
      .property("size", Edm.string_, "Size")
      .property("state", Edm.string_, "State")
      .property("minClusters", Edm.int32, "Min. Clusters")
      .property("maxClusters", Edm.int32, "Max. Clusters")
      .property("autoStopMinutes", Edm.int32, "Auto Stop (min)")
      .property("photonEnabled", Edm.boolean, "Photon"), "tags", "Tags")
      .property("jdbcUrl", Edm.string_, "JDBC URL")
      .property("startedAt", Edm.dateTimeOffset, "Started At")
      .property("stoppedAt", Edm.dateTimeOffset, "Stopped At")
      .property("lastActivityAt", Edm.dateTimeOffset, "Last Activity")
      .property("jobCount", Edm.int32, "Jobs")
      .computed("state", "jdbcUrl", "startedAt", "stoppedAt", "lastActivityAt", "jobCount"))
    .writable()
    .titled("SQL Warehouse", "SQL Warehouses", "name", "state")
    .columns("name", "workspaceName", "state", "warehouseType", "size", "maxClusters", "autoStopMinutes")
    .filters("workspaceId", "state", "warehouseType", "size")
    .scopes(readScope, manageScope);

  // ── development ─────────────────────────────────────────────────────────
  audited(inWorkspace(m.entitySet("Notebooks", "Notebook")
      .property("id", Edm.string_, "Notebook", false))
      .property("path", Edm.string_, "Path", false)
      .property("name", Edm.string_, "Name")
      .property("description", Edm.string_, "Description")
      .property("language", Edm.string_, "Language")
      .property("format", Edm.string_, "Format")
      .property("content", Edm.string_, "Source")
      .property("revision", Edm.int32, "Revision")
      .property("sizeBytes", Edm.int64, "Size (Bytes)")
      .property("jobCount", Edm.int32, "Jobs")
      .computed("revision", "sizeBytes", "jobCount"))
    .writable()
    .titled("Notebook", "Notebooks", "name", "path")
    .columns("name", "path", "language", "workspaceName", "revision", "createdBy", "updatedAt")
    .filters("workspaceId", "language", "format", "createdBy")
    .scopes(readScope, developScope);

  audited(inWorkspace(m.entitySet("Jobs", "Job")
      .property("id", Edm.string_, "Job", false)
      .property("name", Edm.string_, "Name", false))
      .property("description", Edm.string_, "Description")
      .property("status", Edm.string_, "Status")
      .property("taskType", Edm.string_, "Task Type")
      .property("notebookPath", Edm.string_, "Notebook")
      .property("entryPoint", Edm.string_, "Entry Point")
      .property("clusterId", Edm.string_, "Cluster")
      .property("clusterName", Edm.string_, "Cluster Name")
      .property("warehouseId", Edm.string_, "SQL Warehouse")
      .property("warehouseName", Edm.string_, "SQL Warehouse Name")
      .property("schedule", Edm.string_, "Schedule (Cron)")
      .property("timezone", Edm.string_, "Time Zone")
      .property("maxRetries", Edm.int32, "Max. Retries")
      .property("retryIntervalSeconds", Edm.int32, "Retry Interval (s)")
      .property("timeoutSeconds", Edm.int32, "Timeout (s)")
      .property("maxConcurrentRuns", Edm.int32, "Max. Concurrent Runs")
      .property("parameters", Edm.string_, "Parameters (JSON)")
      .property("emailOnFailure", Edm.string_, "E-Mail on Failure")
      .property("scheduled", Edm.boolean, "Scheduled")
      .property("runCount", Edm.int32, "Runs")
      .property("activeRunCount", Edm.int32, "Active Runs")
      .property("lastRunState", Edm.string_, "Last Run")
      .property("lastRunAt", Edm.dateTimeOffset, "Last Run At")
      .computed("clusterName", "warehouseName", "scheduled", "runCount", "activeRunCount", "lastRunState", "lastRunAt"))
    .writable()
    .titled("Job", "Jobs", "name", "taskType")
    .columns("name", "workspaceName", "status", "taskType", "schedule", "lastRunState", "activeRunCount")
    .filters("workspaceId", "status", "taskType", "clusterId", "warehouseId", "createdBy")
    .scopes(readScope, developScope);

  audited(m.entitySet("Runs", "Run")
      .property("id", Edm.string_, "Run", false)
      .property("jobId", Edm.string_, "Job")
      .property("jobName", Edm.string_, "Job Name")
      .property("workspaceId", Edm.string_, "Workspace")
      .property("runNumber", Edm.int32, "Run")
      .property("state", Edm.string_, "State")
      .property("trigger", Edm.string_, "Trigger")
      .property("attempt", Edm.int32, "Attempt")
      .property("retryOf", Edm.string_, "Retry Of")
      .property("clusterId", Edm.string_, "Cluster")
      .property("warehouseId", Edm.string_, "SQL Warehouse")
      .property("parameters", Edm.string_, "Parameters (JSON)")
      .property("stateMessage", Edm.string_, "State Message")
      .property("startedAt", Edm.dateTimeOffset, "Started At")
      .property("endedAt", Edm.dateTimeOffset, "Ended At")
      .property("durationSeconds", Edm.int64, "Duration (s)")
      .property("active", Edm.boolean, "Active")
      .property("canRetry", Edm.boolean, "Can Retry"))
    .writable(false, false, true)
    .titled("Job Run", "Job Runs", "jobName", "state")
    .columns("jobName", "runNumber", "state", "trigger", "attempt", "startedAt", "durationSeconds", "createdBy")
    .filters("jobId", "workspaceId", "state", "trigger", "clusterId", "createdBy")
    .scopes(readScope, manageScope);

  // ── data ────────────────────────────────────────────────────────────────
  audited(listed(inWorkspace(m.entitySet("Tables", "Table")
      .property("id", Edm.string_, "Table", false))
      .property("catalogName", Edm.string_, "Catalog")
      .property("schemaName", Edm.string_, "Schema")
      .property("tableName", Edm.string_, "Table Name", false)
      .property("fullName", Edm.string_, "Full Name")
      .property("tableType", Edm.string_, "Type")
      .property("format", Edm.string_, "Format")
      .property("storageLocation", Edm.string_, "Storage Location")
      .property("viewDefinition", Edm.string_, "View Definition"), "columns", "Columns")
      .property("comment", Edm.string_, "Comment")
      .computed("fullName")
      .immutableProps("catalogName", "schemaName", "tableName", "tableType"))
    .writable()
    .titled("Table", "Tables", "fullName", "comment")
    .columns("fullName", "tableType", "format", "workspaceName", "createdBy", "comment")
    .filters("workspaceId", "catalogName", "schemaName", "tableType", "format", "createdBy")
    .scopes(readScope, developScope);

  audited(listed(inWorkspace(m.entitySet("DataProducts", "DataProduct")
      .property("id", Edm.string_, "Data Product", false)
      .property("name", Edm.string_, "Name", false))
      .property("description", Edm.string_, "Description")
      .property("provider", Edm.string_, "Provider")
      .property("sourceSystem", Edm.string_, "Source System")
      .property("version", Edm.string_, "Version")
      .property("status", Edm.string_, "Status")
      .property("shareMode", Edm.string_, "Share Mode")
      .property("targetCatalog", Edm.string_, "Target Catalog")
      .property("targetSchema", Edm.string_, "Target Schema"), "tags", "Tags")
      .property("target", Edm.string_, "Target")
      .property("lastSyncAt", Edm.dateTimeOffset, "Last Sync")
      .property("syncCount", Edm.int32, "Syncs")
      .computed("target", "lastSyncAt", "syncCount"))
    .writable()
    .titled("Data Product", "Data Products", "name", "provider")
    .columns("name", "provider", "status", "version", "target", "lastSyncAt")
    .filters("workspaceId", "status", "provider", "shareMode")
    .scopes(readScope, manageScope);

  // ── machine learning ────────────────────────────────────────────────────
  audited(listed(inWorkspace(m.entitySet("Experiments", "Experiment")
      .property("id", Edm.string_, "Experiment", false)
      .property("name", Edm.string_, "Name", false))
      .property("description", Edm.string_, "Description")
      .property("artifactLocation", Edm.string_, "Artifact Location")
      .property("effectiveArtifactLocation", Edm.string_, "Artifacts")
      .property("lifecycleStage", Edm.string_, "Lifecycle"), "tags", "Tags")
      .property("modelCount", Edm.int32, "Models")
      .computed("effectiveArtifactLocation", "modelCount"))
    .writable()
    .titled("Experiment", "Experiments", "name", "description")
    .columns("name", "workspaceName", "lifecycleStage", "modelCount", "createdBy")
    .filters("workspaceId", "lifecycleStage", "createdBy")
    .scopes(readScope, developScope);

  audited(listed(inWorkspace(m.entitySet("Models", "Model")
      .property("id", Edm.string_, "Model", false)
      .property("name", Edm.string_, "Name", false))
      .property("description", Edm.string_, "Description")
      .property("experimentId", Edm.string_, "Experiment")
      .property("experimentName", Edm.string_, "Experiment Name")
      .property("stage", Edm.string_, "Stage")
      .property("latestVersion", Edm.int32, "Version")
      .property("source", Edm.string_, "Source"), "tags", "Tags")
      .property("stageChangedAt", Edm.dateTimeOffset, "Stage Since")
      .computed("experimentName", "stage", "latestVersion", "stageChangedAt"))
    .writable()
    .titled("Model", "Models", "name", "stage")
    .columns("name", "workspaceName", "stage", "latestVersion", "experimentName", "createdBy")
    .filters("workspaceId", "stage", "experimentId", "createdBy")
    .scopes(readScope, developScope);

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
  m.action("SetWorkspaceStatus", "Workspace").parameter("id", Edm.string_, false)
    .parameter("status", Edm.string_, false).labelled("Set Status").requires(manageScope);
  m.action("StartCluster", "Cluster").parameter("id", Edm.string_, false).labelled("Start").requires(developScope);
  m.action("TerminateCluster", "Cluster").parameter("id", Edm.string_, false).labelled("Terminate").requires(developScope);
  m.action("RestartCluster", "Cluster").parameter("id", Edm.string_, false).labelled("Restart").requires(developScope);
  m.action("ResizeCluster", "Cluster").parameter("id", Edm.string_, false).parameter("numWorkers", Edm.int32, false)
    .labelled("Resize").requires(developScope);
  m.action("StartWarehouse", "Warehouse").parameter("id", Edm.string_, false).labelled("Start").requires(operateScope);
  m.action("StopWarehouse", "Warehouse").parameter("id", Edm.string_, false).labelled("Stop").requires(operateScope);
  m.action("RunJob", "Run").parameter("id", Edm.string_, false).parameter("parameters", Edm.string_)
    .labelled("Run Now").requires(developScope);
  m.action("CancelRun", "Run").parameter("id", Edm.string_, false).labelled("Cancel").requires(developScope);
  m.action("RetryRun", "Run").parameter("id", Edm.string_, false).labelled("Repair Run").requires(developScope);
  m.action("SetRunState", "Run").parameter("id", Edm.string_, false).parameter("state", Edm.string_, false)
    .parameter("message", Edm.string_).labelled("Report State").requires(operateScope);
  m.action("SyncDataProduct", "DataProduct").parameter("id", Edm.string_, false).labelled("Synchronize")
    .requires(operateScope);
  m.action("TransitionModelStage", "Model").parameter("id", Edm.string_, false).parameter("stage", Edm.string_, false)
    .labelled("Transition Stage").requires(developScope);
  m.action("RegisterModelVersion", "Model").parameter("id", Edm.string_, false).parameter("source", Edm.string_)
    .labelled("Register Version").requires(developScope);
  m.action("RunHousekeeping", "HousekeepingResult").labelled("Clean Up").requires(manageScope);
  m.action("UnlockUser", "User").parameter("id", Edm.string_, false).labelled("Unlock").requires(adminScope);
  m.action("PurgeLogs", "PurgeResult").labelled("Purge Old Entries").requires(adminScope);
  m.action("SeedDemoData", "SeedResult").labelled("Create Demo Content").requires(manageScope);
  return m;
}

/// Members of SeedResult / HousekeepingResult.
enum string[] seedResultNames = [
    "workspaces", "clusters", "warehouses", "notebooks", "jobs", "runs", "tables", "dataProducts", "experiments", "models"
  ];
enum string[] housekeepingResultNames = ["logEntries", "runs", "timedOutRuns", "terminatedClusters", "stoppedWarehouses"];

/// "activeRuns" → "Active Runs", "failedRunsLast24h" → "Failed Runs (24 h)"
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

  auto m = responsibilityModel();
  m.validate();
  assert(m.has("Runs") && m.find("Statistics").singleton && m.find("LogEntries").key == "id");
  assert(!m.find("Runs").insertable && m.find("Runs").deletable && m.find("Tables").propertyOf("tableName").immutable_);
  assert(m.find("Clusters").propertyOf("state").computed && m.find("Jobs").propertyOf("workspaceId").immutable_);
  assert(m.findAction("RunJob").returnEdmType == "uim.responsibility.Run");
  assert(statisticLabel("failedRunsLast24h") == "Failed Runs (24 h)" && statisticLabel("activeRuns") == "Active Runs");
  string[] seed, housekeeping;
  static foreach (name; FieldNameTuple!SeedResult)
    seed ~= name;
  static foreach (name; FieldNameTuple!HousekeepingResult)
    housekeeping ~= name;
  assert(seed == seedResultNames && housekeeping == housekeepingResultNames);
}
