/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Entity → row (flat JSON object matching the EDM model). Derived facts
/// (names of referenced resources, counts) are passed in by the engine,
/// which computes them once per request. Password hashes are never part of
/// a row.
module uim.platform.responsibility.presentation.odata.serializers;

import std.traits : FieldNameTuple;
import uim.platform.responsibility;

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

private Json inWorkspaceRow(E)(const E e, string workspaceName) {
  auto j = auditRow(e);
  j["workspaceId"] = e.workspaceId.value;
  j["workspaceName"] = textOrNull(workspaceName);
  return j;
}

private void list(ref Json j, string name, const string[] values, string separator = ", ") {
  j[name] = texts(values);
  j[name ~ "Text"] = values.join(separator);
}

// ── workspaces and compute ────────────────────────────────────────────────

/// Object counts of a workspace.
struct WorkspaceCounts {
  long clusters;
  long runningClusters;
  long warehouses;
  long notebooks;
  long jobs;
}

Json workspaceRow(const Workspace w, const WorkspaceCounts c) {
  auto j = auditRow(w);
  j["name"] = w.name;
  j["description"] = w.description;
  j["region"] = w.region;
  j["cloudProvider"] = cast(string) w.cloudProvider;
  j["tier"] = cast(string) w.tier;
  j["status"] = cast(string) w.status;
  j["url"] = textOrNull(w.url);
  j["effectiveUrl"] = w.effectiveUrl;
  j["storageRoot"] = w.storageRoot;
  j["credentialId"] = w.credentialId;
  j["statusChangedAt"] = isoTime(w.statusChangedAt);
  j["clusterCount"] = c.clusters;
  j["runningClusterCount"] = c.runningClusters;
  j["warehouseCount"] = c.warehouses;
  j["notebookCount"] = c.notebooks;
  j["jobCount"] = c.jobs;
  return j;
}

/// "4", "2–8 (auto)"
string workersText(const Cluster c) {
  return c.autoscaleEnabled ? c.autoscaleMinWorkers.to!string ~ "–" ~ c.autoscaleMaxWorkers.to!string ~ " (auto)"
    : c.numWorkers.to!string;
}

Json clusterRow(const Cluster c, string workspaceName, long jobs) {
  auto j = inWorkspaceRow(c, workspaceName);
  j["name"] = c.name;
  j["description"] = c.description;
  j["clusterType"] = cast(string) c.clusterType;
  j["state"] = cast(string) c.state;
  j["sparkVersion"] = c.sparkVersion;
  j["nodeType"] = c.nodeType;
  j["driverNodeType"] = c.driverNodeType;
  j["numWorkers"] = c.numWorkers;
  j["autoscaleEnabled"] = c.autoscaleEnabled;
  j["autoscaleMinWorkers"] = c.autoscaleMinWorkers;
  j["autoscaleMaxWorkers"] = c.autoscaleMaxWorkers;
  j["autoTerminationMinutes"] = c.autoTerminationMinutes;
  j["photonEnabled"] = c.photonEnabled;
  list(j, "tags", c.tags);
  j["stateMessage"] = textOrNull(c.stateMessage);
  j["startedAt"] = isoTime(c.startedAt);
  j["terminatedAt"] = isoTime(c.terminatedAt);
  j["lastActivityAt"] = isoTime(c.lastActivityAt);
  j["activeWorkers"] = c.activeWorkers;
  j["workersText"] = workersText(c);
  j["jobCount"] = jobs;
  return j;
}

Json warehouseRow(const SqlWarehouse w, string workspaceName, string workspaceUrl, long jobs) {
  auto j = inWorkspaceRow(w, workspaceName);
  j["name"] = w.name;
  j["description"] = w.description;
  j["warehouseType"] = cast(string) w.warehouseType;
  j["size"] = cast(string) w.size;
  j["state"] = cast(string) w.state;
  j["minClusters"] = w.minClusters;
  j["maxClusters"] = w.maxClusters;
  j["autoStopMinutes"] = w.autoStopMinutes;
  j["photonEnabled"] = w.photonEnabled;
  list(j, "tags", w.tags);
  j["jdbcUrl"] = workspaceUrl.length ? Json(w.jdbcUrl(workspaceUrl)) : Json(null);
  j["startedAt"] = isoTime(w.startedAt);
  j["stoppedAt"] = isoTime(w.stoppedAt);
  j["lastActivityAt"] = isoTime(w.lastActivityAt);
  j["jobCount"] = jobs;
  return j;
}

// ── development ───────────────────────────────────────────────────────────

Json notebookRow(const Notebook n, string workspaceName, long jobs) {
  auto j = inWorkspaceRow(n, workspaceName);
  j["path"] = n.path;
  j["name"] = n.name;
  j["description"] = n.description;
  j["language"] = cast(string) n.language;
  j["format"] = cast(string) n.format;
  j["content"] = n.content;
  j["revision"] = n.revision;
  j["sizeBytes"] = n.content.length;
  j["jobCount"] = jobs;
  return j;
}

/// Facts of a job derived from its compute and runs.
struct JobFacts {
  string workspaceName;
  string clusterName;
  string warehouseName;
  long runs;
  long activeRuns;
  string lastRunState;
  long lastRunAt;
}

Json jobRow(const Job job, const JobFacts f) {
  auto j = inWorkspaceRow(job, f.workspaceName);
  j["name"] = job.name;
  j["description"] = job.description;
  j["status"] = cast(string) job.status;
  j["taskType"] = cast(string) job.taskType;
  j["notebookPath"] = textOrNull(job.notebookPath);
  j["entryPoint"] = textOrNull(job.entryPoint);
  j["clusterId"] = textOrNull(job.clusterId.value);
  j["clusterName"] = textOrNull(f.clusterName);
  j["warehouseId"] = textOrNull(job.warehouseId.value);
  j["warehouseName"] = textOrNull(f.warehouseName);
  j["schedule"] = textOrNull(job.schedule);
  j["timezone"] = job.timezone;
  j["maxRetries"] = job.maxRetries;
  j["retryIntervalSeconds"] = job.retryIntervalSeconds;
  j["timeoutSeconds"] = job.timeoutSeconds;
  j["maxConcurrentRuns"] = job.maxConcurrentRuns;
  j["parameters"] = textOrNull(job.parameters);
  j["emailOnFailure"] = textOrNull(job.emailOnFailure);
  j["scheduled"] = job.isScheduled;
  j["runCount"] = f.runs;
  j["activeRunCount"] = f.activeRuns;
  j["lastRunState"] = textOrNull(f.lastRunState);
  j["lastRunAt"] = isoTime(f.lastRunAt);
  return j;
}

Json runRow(const JobRun r, string jobName, int maxRetries, long now) {
  auto j = auditRow(r);
  j["jobId"] = r.jobId.value;
  j["jobName"] = textOrNull(jobName);
  j["workspaceId"] = r.workspaceId.value;
  j["runNumber"] = r.runNumber;
  j["state"] = cast(string) r.state;
  j["trigger"] = cast(string) r.trigger;
  j["attempt"] = r.attempt;
  j["retryOf"] = textOrNull(r.retryOf);
  j["clusterId"] = textOrNull(r.clusterId);
  j["warehouseId"] = textOrNull(r.warehouseId);
  j["parameters"] = textOrNull(r.parameters);
  j["stateMessage"] = textOrNull(r.stateMessage);
  j["startedAt"] = isoTime(r.startedAt);
  j["endedAt"] = isoTime(r.endedAt);
  j["durationSeconds"] = r.durationSeconds(now);
  j["active"] = r.isActive;
  j["canRetry"] = (r.state == RunState.failed || r.state == RunState.timedOut) && r.attempt <= maxRetries;
  return j;
}

// ── data ──────────────────────────────────────────────────────────────────

Json tableRow(const DeltaTable t, string workspaceName) {
  auto j = inWorkspaceRow(t, workspaceName);
  j["catalogName"] = t.catalogName;
  j["schemaName"] = t.schemaName;
  j["tableName"] = t.tableName;
  j["fullName"] = t.fullName;
  j["tableType"] = cast(string) t.tableType;
  j["format"] = cast(string) t.format;
  j["storageLocation"] = textOrNull(t.storageLocation);
  j["viewDefinition"] = textOrNull(t.viewDefinition);
  list(j, "columns", t.columns);
  j["comment"] = t.comment;
  return j;
}

Json dataProductRow(const DataProduct d, string workspaceName) {
  auto j = inWorkspaceRow(d, workspaceName);
  j["name"] = d.name;
  j["description"] = d.description;
  j["provider"] = d.provider;
  j["sourceSystem"] = d.sourceSystem;
  j["version"] = d.version_;
  j["status"] = cast(string) d.status;
  j["shareMode"] = cast(string) d.shareMode;
  j["targetCatalog"] = d.targetCatalog;
  j["targetSchema"] = d.targetSchema;
  list(j, "tags", d.tags);
  j["target"] = d.targetCatalog ~ "." ~ d.targetSchema;
  j["lastSyncAt"] = isoTime(d.lastSyncAt);
  j["syncCount"] = d.syncCount;
  return j;
}

// ── machine learning ──────────────────────────────────────────────────────

Json experimentRow(const MlExperiment e, string workspaceName, long models) {
  auto j = inWorkspaceRow(e, workspaceName);
  j["name"] = e.name;
  j["description"] = e.description;
  j["artifactLocation"] = textOrNull(e.artifactLocation);
  j["effectiveArtifactLocation"] = e.effectiveArtifactLocation;
  j["lifecycleStage"] = cast(string) e.lifecycleStage;
  list(j, "tags", e.tags);
  j["modelCount"] = models;
  return j;
}

Json modelRow(const MlModel m, string workspaceName, string experimentName) {
  auto j = inWorkspaceRow(m, workspaceName);
  j["name"] = m.name;
  j["description"] = m.description;
  j["experimentId"] = textOrNull(m.experimentId.value);
  j["experimentName"] = textOrNull(experimentName);
  j["stage"] = cast(string) m.stage;
  j["latestVersion"] = m.latestVersion;
  j["source"] = textOrNull(m.source);
  list(j, "tags", m.tags);
  j["stageChangedAt"] = isoTime(m.stageChangedAt);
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

Json statisticsRow(const RspStatistics s) @trusted {
  auto j = Json.emptyObject;
  static foreach (name; FieldNameTuple!RspStatistics) {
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
  Cluster c;
  c.autoscaleEnabled = true;
  c.autoscaleMinWorkers = 2;
  c.autoscaleMaxWorkers = 8;
  assert(workersText(c) == "2–8 (auto)" && clusterRow(c, "WS", 1)["workspaceName"].get!string == "WS");
  JobRun r;
  r.state = RunState.failed;
  assert(runRow(r, "", 1, 0)["canRetry"].get!bool && !runRow(r, "", 0, 0)["canRetry"].get!bool);
  DeltaTable t;
  t.tableName = "Orders";
  assert(tableRow(t, "")["fullName"].get!string == "main.default.orders");
  assert(resultRow(SeedResult(1, 2, 3, 4, 5, 6, 7, 8, 9, 10))["models"].get!long == 10);
}
