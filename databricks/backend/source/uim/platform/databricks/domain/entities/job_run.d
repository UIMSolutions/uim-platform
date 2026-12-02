/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// One run of a job: who or what triggered it, its attempt (retries), the
/// cluster it ran on, the parameters, its state and timing. Runs are created
/// by RunJob / RetryRun only and follow domain.services.runs.
module uim.platform.databricks.domain.entities.job_run;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

struct JobRun {
  mixin TenantEntity!JobRunId;

  JobId jobId;
  WorkspaceId workspaceId;
  int runNumber; /// 1, 2, … per job
  RunState state = RunState.queued;
  RunTrigger trigger = RunTrigger.manual;
  int attempt = 1; /// 1 = first attempt, 2 = first retry, …
  string retryOf; /// the run this one repairs
  string clusterId; /// the cluster or "job-cluster"
  string warehouseId;
  string parameters; /// JSON object
  string stateMessage;
  long startedAt;
  long endedAt;

  /// queued or running.
  bool isActive() const {
    return state == RunState.queued || state == RunState.running;
  }

  /// Seconds between start and end (or now for running runs).
  long durationSeconds(long now) const {
    if (startedAt == 0)
      return 0;
    auto end = endedAt > 0 ? endedAt : now;
    return end > startedAt ? (end - startedAt) / hnsecsPerSecondL : 0;
  }

  void validate() const {
    requireId(jobId.value, "jobId");
    requireId(workspaceId.value, "workspaceId");
    requireOptionalJsonObject(parameters, "parameters");
    requireMaxLength(stateMessage, 2000, "stateMessage");
  }
}

///
unittest {
  JobRun r;
  r.jobId = JobId("j");
  r.workspaceId = WorkspaceId("w");
  r.validate();
  assert(r.isActive && r.durationSeconds(5) == 0);
  r.startedAt = plusSeconds(0, 10);
  r.endedAt = plusSeconds(0, 70);
  assert(r.durationSeconds(0) == 60);
}
