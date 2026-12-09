/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Pipeline stages and the progress of a build job: stages run in the
/// order build → test → deploy; a report of the runner passes or fails the
/// current stage.
module uim.platform.build_code.domain.services.stages;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

/// Validated, de-duplicated stages in execution order. Throws invalid for
/// unknown stages and — unless allowEmpty — for an empty list.
string[] normalizeStages(const string[] stages, bool allowEmpty) {
  bool[string] wanted;
  foreach (s; stages) {
    if (s.strip.length == 0)
      continue;
    wanted[cast(string) parseDomainEnum!PipelineStage(s, "stages")] = true;
  }
  if (wanted.length == 0 && !allowEmpty)
    throw BcdException.invalid("error.stagesRequired");
  string[] result;
  foreach (st; stageOrder)
    if (cast(string) st in wanted)
      result ~= cast(string) st;
  return result;
}

/// Outcome of a stage report.
enum StageOutcome : string {
  passed = "passed",
  failed = "failed"
}

/// Apply a stage report to a running job: passed → the next stage (or
/// succeeded after the last), failed → failed in the current stage. The
/// caller checks that the job is running. Returns true if the job finished.
bool applyStageReport(ref BuildJob job, StageOutcome outcome, string message, long now) {
  job.message = message.strip;
  if (outcome == StageOutcome.failed) {
    job.status = JobStatus.failed;
    job.finishedAt = now;
    return true;
  }
  if (job.currentStage.length && !job.passedStages.canFind(job.currentStage))
    job.passedStages ~= job.currentStage;
  auto next = job.stages.filter!(s => !job.passedStages.canFind(s));
  if (next.empty) {
    job.status = JobStatus.succeeded;
    job.currentStage = "";
    job.finishedAt = now;
    return true;
  }
  job.currentStage = next.front;
  return false;
}

///
unittest {
  assert(normalizeStages(["deploy", "BUILD", "build"], false) == ["build", "deploy"]);
  assert(normalizeStages([], true).length == 0);
  assert(failsWith(BcdErrorKind.invalid, () { normalizeStages([], false); }));
  assert(failsWith(BcdErrorKind.invalid, () { normalizeStages(["package"], false); }));
  BuildJob j;
  j.stages = ["build", "test"];
  j.currentStage = "build";
  assert(!applyStageReport(j, StageOutcome.passed, "compiled", 5) && j.currentStage == "test");
  assert(applyStageReport(j, StageOutcome.passed, "green", 6) && j.status == JobStatus.succeeded && j.finishedAt == 6);
  BuildJob k;
  k.stages = ["build"];
  k.currentStage = "build";
  assert(applyStageReport(k, StageOutcome.failed, "error", 7) && k.status == JobStatus.failed && k.currentStage == "build");
}
