/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A build job: one run of a pipeline (number 1, 2, … per pipeline). It
/// starts in the first stage; the CI runner reports each stage as passed
/// (the next stage starts, after the last one the job succeeded) or failed.
/// Jobs can be cancelled; the housekeeping fails jobs that run longer than
/// jobTimeoutMinutes. The job builds the project version of its start.
module uim.platform.build_code.domain.entities.build_job;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

struct BuildJob {
  mixin TenantEntity!BuildJobId;

  PipelineId pipelineId;
  ProjectId projectId;
  long number; /// per pipeline
  PipelineTrigger trigger = PipelineTrigger.manual;
  JobStatus status = JobStatus.running;
  string branch;
  string commitId;
  string version_; /// project version built
  string[] stages; /// of the pipeline when it started
  string[] passedStages;
  string currentStage; /// running: the stage in progress; failed: the failed stage
  long startedAt;
  long finishedAt;
  string message; /// last report of the runner
  DeploymentId deploymentId; /// created by the deploy stage

  bool isRunning() const {
    return status == JobStatus.running;
  }

  /// Duration in milliseconds (running: until now).
  long durationMsAt(long now) const {
    auto end = finishedAt > 0 ? finishedAt : now;
    return startedAt > 0 && end > startedAt ? (end - startedAt) / 10_000 : 0;
  }

  /// Progress 0-100 (passed stages of all stages).
  long progressPercent() const {
    if (status == JobStatus.succeeded)
      return 100;
    return stages.length ? cast(long)(passedStages.length * 100 / stages.length) : 0;
  }

  void validate() const {
    requireId(id.value, "jobId");
    requireId(pipelineId.value, "pipelineId");
    requireId(projectId.value, "projectId");
    requireCommit(commitId);
    requireMaxLength(message, 2000, "message");
  }
}

///
unittest {
  BuildJob j;
  j.id = BuildJobId("j1");
  j.pipelineId = PipelineId("ci");
  j.projectId = ProjectId("bookshop");
  j.stages = ["build", "test"];
  j.passedStages = ["build"];
  j.startedAt = 10_000_000;
  j.validate();
  assert(j.progressPercent == 50 && j.durationMsAt(30_000_000) == 2000 && j.isRunning);
  j.commitId = "xyz";
  assert(failsWith(BcdErrorKind.invalid, () { j.validate(); }));
}
