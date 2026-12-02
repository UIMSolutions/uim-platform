/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Registered models (Develop; others' models: Manage). The name is unique
/// within the workspace; a tracked model refers to an experiment of the same
/// workspace. Stage transitions follow domain.services.models: production
/// and archiving need Operate. A model in production cannot be deleted.
module uim.platform.databricks.application.usecases.models;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

class ManageModelsUseCase : OwnedResourceInteractor!(MlModel, MlModelId, ModelInput), IManageModels {
  this(DbxRepositories repos, IClock clock, IAuditTrail audit, IDbxUnitOfWork unitOfWork, DbxPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IDbxRepository!(MlModel, MlModelId) store() {
    return repos.models;
  }

  protected override string term() {
    return "model";
  }

  protected override string eventPrefix() {
    return "model";
  }

  protected override ModelInput toInput(const MlModel e) {
    return ModelInput(e.workspaceId.value, e.name, e.description, e.experimentId.value, e.source, e.tags.dup);
  }

  protected override void fromInput(TenantId t, ref MlModel e, ModelInput i, bool creating, const Caller caller) {
    auto ws = workspaceOf(t, i.workspaceId);
    e.workspaceId = ws.id;
    e.name = i.name.strip;
    e.description = i.description.strip;
    auto experiment = i.experimentId.strip;
    if (experiment.length) {
      auto x = required(repos.experiments.findById(t, MlExperimentId(experiment)), "experiment", experiment);
      requireSameWorkspace("experiment", experiment, x.workspaceId, ws.id);
    }
    e.experimentId = MlExperimentId(experiment);
    e.source = i.source.strip;
    e.tags = cleanList(i.tags);
    if (creating)
      e.stageChangedAt = e.createdAt;
  }

  protected override void beforeSave(TenantId t, ref MlModel e, bool creating, const string[] changed, const Caller caller) {
    auto name = e.name;
    if (taken(t, e, (const MlModel o) => o.name == name))
      throw DbxException.ruleViolation("rule.nameExists", "@term.model", e.name, e.workspaceId.value);
  }

  protected override Json beforeRemove(TenantId t, const MlModel e, const Caller caller) {
    if (e.stage == ModelStage.production)
      throw DbxException.ruleViolation("rule.modelInProduction", e.id.value);
    return Json.emptyObject;
  }

  MlModel transitionStage(TenantId t, MlModelId id, string stage, const Caller caller) {
    auto m = get(t, id, caller);
    auto to = parseDomainEnum!ModelStage(stage, "stage");
    auto from = m.stage;
    if (needsOperate(from, to))
      caller.require(operateScope);
    else
      caller.requireOwnerOr(m.createdBy, developScope, operateScope);
    transition(m, to, now);
    stampUpdated(m, caller.user, now);
    repos.models.save(m);
    emit("model.stageChanged", t, caller.user, m.id.value, Json([
        "from": Json(cast(string) from), "to": Json(cast(string) to), "version": Json(m.latestVersion)
      ]));
    return m;
  }

  MlModel registerVersion(TenantId t, MlModelId id, string source, const Caller caller) {
    auto m = get(t, id, caller);
    caller.requireOwnerOr(m.createdBy, developScope, operateScope);
    if (m.stage == ModelStage.production)
      caller.require(operateScope); // replacing the production version is an operations decision
    .registerVersion(m, source, now);
    m.validate();
    stampUpdated(m, caller.user, now);
    repos.models.save(m);
    emit("model.versionRegistered", t, caller.user, m.id.value, Json(["version": Json(m.latestVersion)]));
    return m;
  }
}
