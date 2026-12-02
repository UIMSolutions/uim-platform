/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Jobs (Develop; others' jobs: Manage). Notebook tasks need an existing
/// notebook of the workspace, SQL tasks a SQL warehouse; a referenced
/// cluster must belong to the workspace. Running: the owner with Develop,
/// everybody else Operate. A job with active runs cannot be deleted; its
/// finished runs are deleted with it.
module uim.platform.databricks.application.usecases.jobs;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

class ManageJobsUseCase : OwnedResourceInteractor!(Job, JobId, JobInput), IManageJobs {
  this(DbxRepositories repos, IClock clock, IAuditTrail audit, IDbxUnitOfWork unitOfWork, DbxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDbxRepository!(Job, JobId) store() {
    return repos.jobs;
  }

  protected override string term() {
    return "job";
  }

  protected override string eventPrefix() {
    return "job";
  }

  protected override JobInput toInput(const Job e) {
    return JobInput(e.workspaceId.value, e.name, e.description, cast(string) e.status, cast(string) e.taskType,
      e.notebookPath, e.entryPoint, e.clusterId.value, e.warehouseId.value, e.schedule, e.timezone, e.maxRetries,
      e.retryIntervalSeconds, e.timeoutSeconds, e.maxConcurrentRuns, e.parameters, e.emailOnFailure);
  }

  protected override void fromInput(TenantId t, ref Job e, JobInput i, bool creating, const Caller caller) {
    auto ws = workspaceOf(t, i.workspaceId);
    e.workspaceId = ws.id;
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.status = parseDomainEnumOr!JobStatus(i.status, JobStatus.active, "status");
    e.taskType = parseDomainEnumOr!JobTaskType(i.taskType, JobTaskType.notebook, "taskType");
    e.notebookPath = i.notebookPath.strip;
    e.entryPoint = i.entryPoint.strip;
    auto cluster = i.clusterId.strip;
    e.clusterId = cluster.length ? clusterOf(t, cluster, ws.id).id : ClusterId.init;
    auto warehouse = i.warehouseId.strip;
    e.warehouseId = warehouse.length ? warehouseOf(t, warehouse, ws.id).id : SqlWarehouseId.init;
    e.schedule = i.schedule.strip;
    e.timezone = i.timezone.strip.length ? i.timezone.strip : "UTC";
    e.maxRetries = i.maxRetries;
    e.retryIntervalSeconds = i.retryIntervalSeconds;
    e.timeoutSeconds = i.timeoutSeconds;
    e.maxConcurrentRuns = i.maxConcurrentRuns;
    e.parameters = i.parameters.strip;
    e.emailOnFailure = i.emailOnFailure.strip;
  }

  protected override void beforeSave(TenantId t, ref Job e, bool creating, const string[] changed, const Caller caller) {
    if (e.taskType == JobTaskType.notebook) {
      auto path = e.notebookPath;
      auto exists = repos.notebooks.findByReference(t, "workspaceId", e.workspaceId.value).any!(n => n.path == path);
      if (!exists)
        throw DbxException.ruleViolation("rule.notebookMissing", path, e.workspaceId.value);
    }
  }

  protected override Json beforeRemove(TenantId t, const Job e, const Caller caller) {
    auto active = activeRuns(t, e.id).length;
    if (active > 0)
      throw DbxException.ruleViolation("rule.jobHasActiveRuns", e.id.value, active.to!string);
    return Json(["runs": Json(repos.runs.removeByReference(t, "jobId", e.id.value))]);
  }

  JobRun run(TenantId t, JobId id, string parameters, const Caller caller) {
    auto job = get(t, id, caller);
    caller.requireOwnerOr(job.createdBy, developScope, operateScope);
    return launch(t, job, RunTrigger.manual, 1, "", parameters, caller.user);
  }
}
