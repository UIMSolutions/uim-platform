/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// MLflow experiments (Develop; others' experiments: Manage). The name (a
/// workspace path) is unique within the workspace; an experiment that
/// registered models refer to cannot be deleted.
module uim.platform.databricks.application.usecases.experiments;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

class ManageExperimentsUseCase : OwnedResourceInteractor!(MlExperiment, MlExperimentId, ExperimentInput),
IManageExperiments {
  this(DbxRepositories repos, IClock clock, IAuditTrail audit, IDbxUnitOfWork unitOfWork, DbxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDbxRepository!(MlExperiment, MlExperimentId) store() {
    return repos.experiments;
  }

  protected override string term() {
    return "experiment";
  }

  protected override string eventPrefix() {
    return "experiment";
  }

  protected override ExperimentInput toInput(const MlExperiment e) {
    return ExperimentInput(e.workspaceId.value, e.name, e.description, e.artifactLocation, cast(string) e.lifecycleStage,
      e.tags.dup);
  }

  protected override void fromInput(TenantId t, ref MlExperiment e, ExperimentInput i, bool creating, const Caller caller) {
    e.workspaceId = workspaceOf(t, i.workspaceId).id;
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.artifactLocation = i.artifactLocation.strip;
    e.lifecycleStage = parseDomainEnumOr!ExperimentStage(i.lifecycleStage, ExperimentStage.active, "lifecycleStage");
    e.tags = cleanList(i.tags);
  }

  protected override void beforeSave(TenantId t, ref MlExperiment e, bool creating, const string[] changed,
    const Caller caller) {
    auto name = e.name;
    if (taken(t, e, (const MlExperiment o) => o.name == name))
      throw DbxException.ruleViolation("rule.nameExists", "@term.experiment", e.name, e.workspaceId.value);
  }

  protected override Json beforeRemove(TenantId t, const MlExperiment e, const Caller caller) {
    auto models = repos.models.countByReference(t, "experimentId", e.id.value);
    if (models > 0)
      throw DbxException.ruleViolation("rule.experimentInUse", e.id.value, models.to!string);
    return Json.emptyObject;
  }
}
