/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A registered model of the MLflow model registry: the latest version, the
/// stage of that version (none → staging → production → archived, see
/// domain.services.models) and the artifact it was registered from.
module uim.platform.databricks.domain.entities.ml_model;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

struct MlModel {
  mixin TenantEntity!MlModelId;

  WorkspaceId workspaceId;
  string name;
  string description;
  MlExperimentId experimentId; /// "" = not tracked
  ModelStage stage = ModelStage.none_;
  int latestVersion = 1;
  string source; /// artifact URI of the latest version (runs:/…, dbfs:/…, s3://…)
  string[] tags;
  long stageChangedAt;

  void validate() const {
    requireId(id.value, "id");
    requireId(workspaceId.value, "workspaceId");
    requireText(name, "name");
    requireMaxLength(name, 256, "name");
    requireMaxLength(description, 2000, "description");
    requireOptionalId(experimentId.value, "experimentId");
    requireRange(latestVersion, 1, 1_000_000, "version");
    requireMaxLength(source, 1024, "source");
    requireTags(tags);
  }
}

///
unittest {
  MlModel m;
  m.id = MlModelId("churn");
  m.workspaceId = WorkspaceId("w");
  m.name = "churn_classifier";
  m.validate();
  m.latestVersion = 0;
  assert(failsWith(DbxErrorKind.invalid, () { m.validate(); }));
}
