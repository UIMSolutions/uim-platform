/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action): audit log and job
/// run retention, runs beyond the timeout of their job (→ timedOut, which
/// frees their slot), clusters idle longer than their auto termination and
/// SQL warehouses idle longer than their auto stop. All in one batch.
module uim.platform.responsibility.application.usecases.housekeeping;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : RspInteractor, IHousekeeping {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));

      // overdue runs time out (and free their slot for queued runs)
      int[string] timeouts;
      foreach (j; repos.jobs.findAll(t))
        timeouts[j.id.value] = j.timeoutSeconds;
      bool[string] freed;
      foreach (x; repos.runs.findAll(t))
        if (isOverdue(x, timeouts.get(x.jobId.value, 0), at)) {
          transition(x, RunState.timedOut, at, "timeout after " ~ timeouts[x.jobId.value].to!string ~ " s");
          stampUpdated(x, actor, at);
          repos.runs.save(x);
          freed[x.jobId.value] = true;
          r.timedOutRuns++;
          emit("run.timedOut", t, actor, x.id.value, Json(["job": Json(x.jobId.value)]));
        }
      foreach (job, _; freed)
        startQueued(t, JobId(job), actor);

      // finished runs beyond the retention
      foreach (x; repos.runs.findAll(t))
        if (isFinalState(x.state) && x.endedAt > 0 && plusDays(x.endedAt, policy.runRetentionDays) < at
          && repos.runs.removeById(t, x.id))
          r.runs++;

      // idle compute; clusters busy with a running run are not idle
      bool[string] busy;
      foreach (x; repos.runs.findAll(t))
        if (x.state == RunState.running)
          busy[x.clusterId] = true;
      foreach (c; repos.clusters.findAll(t))
        if (c.isIdleAt(at) && c.id.value !in busy) {
          terminateCluster(c, at, "inactive for " ~ c.autoTerminationMinutes.to!string ~ " minutes");
          stampUpdated(c, actor, at);
          repos.clusters.save(c);
          r.terminatedClusters++;
          emit("cluster.autoTerminated", t, actor, c.id.value);
        }
      foreach (w; repos.warehouses.findAll(t))
        if (w.isIdleAt(at)) {
          stopWarehouse(w, at);
          stampUpdated(w, actor, at);
          repos.warehouses.save(w);
          r.stoppedWarehouses++;
          emit("warehouse.autoStopped", t, actor, w.id.value);
        }
    });
    if (r.logEntries + r.runs + r.timedOutRuns + r.terminatedClusters + r.stoppedWarehouses > 0)
      emit("housekeeping.done", t, actor, t.value, Json([
          "logEntries": Json(r.logEntries), "runs": Json(r.runs), "timedOutRuns": Json(r.timedOutRuns),
          "terminatedClusters": Json(r.terminatedClusters), "stoppedWarehouses": Json(r.stoppedWarehouses)
        ]));
    return r;
  }
}
