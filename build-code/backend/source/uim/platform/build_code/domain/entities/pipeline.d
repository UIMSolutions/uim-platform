/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A CI/CD pipeline of a project: a branch, a trigger (manual, push,
/// scheduled every intervalHours) and the stages build → test → deploy. A
/// pipeline with the deploy stage names the platform and the landscape it
/// deploys to; a production pipeline only requests the release (four eyes).
module uim.platform.build_code.domain.entities.pipeline;

import uim.platform.build_code;

mixin(ShowModule!());

@safe:

struct Pipeline {
  mixin TenantEntity!PipelineId;

  ProjectId projectId;
  string name;
  string branch = "main";
  PipelineTrigger trigger = PipelineTrigger.manual;
  long intervalHours; /// scheduled pipelines: hours between runs (1-168)
  string[] stages; /// in execution order
  Platform platform = Platform.cloudFoundry; /// deploy stage
  Landscape landscape = Landscape.development; /// deploy stage
  bool active = true;
  long lastRunAt;
  long runs; /// number of the last job

  bool deploys() const {
    return stages.canFind(cast(string) PipelineStage.deploy);
  }

  /// A scheduled pipeline that is due at now.
  bool isDueAt(long now) const {
    return active && trigger == PipelineTrigger.scheduled && intervalHours > 0
      && (lastRunAt == 0 || plusSeconds(lastRunAt, intervalHours * 3600) <= now);
  }

  void validate() const {
    requireId(id.value, "pipelineId");
    requireId(projectId.value, "projectId");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireBranch(branch);
    normalizeStages(stages, false);
    if (trigger == PipelineTrigger.scheduled)
      requireRange(intervalHours, 1, 168, "intervalHours");
  }
}

///
unittest {
  Pipeline p;
  p.id = PipelineId("ci");
  p.projectId = ProjectId("bookshop");
  p.name = "CI";
  assert(failsWith(BcdErrorKind.invalid, () { p.validate(); }), "stages required");
  p.stages = ["build", "test", "deploy"];
  p.validate();
  assert(p.deploys && !p.isDueAt(1));
  p.trigger = PipelineTrigger.scheduled;
  assert(failsWith(BcdErrorKind.invalid, () { p.validate(); }), "interval required");
  p.intervalHours = 2;
  p.validate();
  assert(p.isDueAt(1));
  p.lastRunAt = 100;
  assert(!p.isDueAt(plusSeconds(100, 7199)) && p.isDueAt(plusSeconds(100, 7200)));
}
