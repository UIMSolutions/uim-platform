/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Job runs. They are created by RunJob and RetryRun only. Owners (who
/// triggered the run) cancel and retry with Develop, everybody else needs
/// Operate. Executors (or operators, Operate) report the states; a finished
/// run frees a slot for the next queued run of its job. Only finished runs
/// can be deleted (Manage).
module uim.platform.databricks.application.usecases.runs;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

class ManageRunsUseCase : DbxInteractor, IManageRuns {
  this(DbxRepositories repos, IClock clock, IAuditTrail audit, IDbxUnitOfWork unitOfWork, DbxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  JobRun get(TenantId t, JobRunId id, const Caller caller) {
    return required(repos.runs.findById(t, id), "run", id.value);
  }

  JobRun[] list(TenantId t, const Caller caller) {
    return repos.runs.findAll(t);
  }

  JobRun cancel(TenantId t, JobRunId id, const Caller caller) {
    auto r = get(t, id, caller);
    caller.requireOwnerOr(r.createdBy, developScope, operateScope);
    return move(t, r, RunState.cancelled, "cancelled by " ~ caller.user.value, caller.user);
  }

  JobRun retry(TenantId t, JobRunId id, const Caller caller) {
    auto r = get(t, id, caller);
    caller.requireOwnerOr(r.createdBy, developScope, operateScope);
    auto job = jobOf(t, r.jobId);
    requireRetryable(r, job.maxRetries);
    auto next = launch(t, job, RunTrigger.retry, r.attempt + 1, r.id.value, r.parameters, caller.user);
    emit("run.retried", t, caller.user, r.id.value, Json(["retry": Json(next.id.value), "attempt": Json(next.attempt)]));
    return next;
  }

  JobRun setState(TenantId t, JobRunId id, string state, string message, const Caller caller) {
    caller.require(operateScope);
    auto r = get(t, id, caller);
    auto to = parseDomainEnum!RunState(state, "state");
    if (!reportableStates.canFind(to))
      throw DbxException.invalid("error.invalidValue", "@field.state", state,
        reportableStates.map!(s => cast(string) s).join(", "));
    return move(t, r, to, message, caller.user);
  }

  void remove(TenantId t, JobRunId id, const Caller caller) {
    caller.require(manageScope);
    auto r = get(t, id, caller);
    if (r.isActive)
      throw DbxException.ruleViolation("rule.runActive", r.id.value, cast(string) r.state);
    repos.runs.removeById(t, id);
    emit("run.deleted", t, caller.user, id.value, Json(["job": Json(r.jobId.value)]));
  }

  /// Apply a transition, keep the compute busy, start the next queued run.
  protected JobRun move(TenantId t, JobRun r, RunState to, string message, UserId actor) {
    auto at = now;
    batch(() {
      transition(r, to, at, message);
      stampUpdated(r, actor, at);
      repos.runs.save(r);
      if (r.clusterId.length && r.clusterId != "job-cluster") {
        auto c = repos.clusters.findById(t, ClusterId(r.clusterId));
        if (!c.isNull && c.state == ClusterState.running) {
          c.lastActivityAt = at;
          repos.clusters.save(c);
        }
      }
      if (isFinalState(to))
        startQueued(t, r.jobId, actor);
    });
    auto data = Json(["job": Json(r.jobId.value), "state": Json(cast(string) to)]);
    if (r.stateMessage.length && (to == RunState.failed || to == RunState.timedOut || to == RunState.cancelled))
      data["message"] = r.stateMessage;
    emit("run." ~ cast(string) to, t, actor, r.id.value, data);
    return r;
  }
}
