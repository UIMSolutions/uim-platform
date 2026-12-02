/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A Databricks job: one task (notebook, Spark JAR, Spark Python, Delta Live
/// Tables pipeline or SQL), an optional cron schedule, retries, a timeout and
/// a limit of concurrent runs. Runs on an existing cluster (clusterId), a SQL
/// warehouse (sql) or a new job cluster.
module uim.platform.databricks.domain.entities.job;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

struct Job {
  mixin TenantEntity!JobId;

  WorkspaceId workspaceId;
  string name;
  string description;
  JobStatus status = JobStatus.active;
  JobTaskType taskType = JobTaskType.notebook;
  string notebookPath; /// notebook tasks
  string entryPoint; /// JAR main class, Python file, pipeline id or SQL query
  ClusterId clusterId; /// "" = a new job cluster per run
  SqlWarehouseId warehouseId; /// sql tasks
  string schedule; /// cron ("" = manual only)
  string timezone = "UTC";
  int maxRetries; /// retries of a failed or timed-out run
  int retryIntervalSeconds = 60;
  int timeoutSeconds; /// 0 = no timeout
  int maxConcurrentRuns = 1; /// further runs wait (queued)
  string parameters; /// JSON object (defaults of the runs)
  string emailOnFailure;

  bool isScheduled() const {
    return schedule.strip.length > 0 && status == JobStatus.active;
  }

  void validate() const {
    requireId(id.value, "jobId");
    requireId(workspaceId.value, "workspaceId");
    requireText(name, "name");
    requireMaxLength(name, 200, "name");
    requireMaxLength(description, 2000, "description");
    requireOptionalId(clusterId.value, "clusterId");
    requireOptionalId(warehouseId.value, "warehouseId");
    final switch (taskType) {
    case JobTaskType.notebook:
      if (notebookPath.strip.length == 0)
        throw DbxException.ruleViolation("rule.taskTarget", cast(string) taskType, "@field.notebookPath");
      requireWorkspacePath(notebookPath, "notebookPath");
      break;
    case JobTaskType.sql:
      if (warehouseId.isNull)
        throw DbxException.ruleViolation("rule.taskTarget", cast(string) taskType, "@field.warehouseId");
      goto case JobTaskType.sparkJar;
    case JobTaskType.sparkJar:
    case JobTaskType.sparkPython:
    case JobTaskType.pipeline:
      if (entryPoint.strip.length == 0)
        throw DbxException.ruleViolation("rule.taskTarget", cast(string) taskType, "@field.entryPoint");
      break;
    }
    requireMaxLength(entryPoint, 8000, "entryPoint");
    requireOptionalCron(schedule, "schedule");
    requireMaxLength(timezone, 64, "timezone");
    requireRange(maxRetries, 0, 10, "maxRetries");
    requireRange(retryIntervalSeconds, 0, 3600, "retryIntervalSeconds");
    requireRange(timeoutSeconds, 0, 7 * 86_400, "timeoutSeconds");
    requireRange(maxConcurrentRuns, 1, 1000, "maxConcurrentRuns");
    requireOptionalJsonObject(parameters, "parameters");
    requireEmail(emailOnFailure, "emailOnFailure");
  }
}

///
unittest {
  Job j;
  j.id = JobId("nightly");
  j.workspaceId = WorkspaceId("w");
  j.name = "Nightly";
  assert(failsWith(DbxErrorKind.ruleViolation, () { j.validate(); }), "notebook path required");
  j.notebookPath = "/Repos/etl/ingest";
  j.schedule = "0 0 2 * * ?";
  j.validate();
  assert(j.isScheduled);
  j.taskType = JobTaskType.sql;
  j.entryPoint = "SELECT 1";
  assert(failsWith(DbxErrorKind.ruleViolation, () { j.validate(); }), "warehouse required");
  j.warehouseId = SqlWarehouseId("bi");
  j.validate();
  j.parameters = "[1]";
  assert(failsWith(DbxErrorKind.invalid, () { j.validate(); }));
}
