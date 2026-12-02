/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An MLflow experiment: groups the training runs of a model. The name is a
/// workspace path ("/Users/ada/churn") and unique within the workspace.
module uim.platform.databricks.domain.entities.ml_experiment;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

struct MlExperiment {
  mixin TenantEntity!MlExperimentId;

  WorkspaceId workspaceId;
  string name;
  string description;
  string artifactLocation; /// "" = dbfs:/databricks/mlflow-tracking/<id>
  ExperimentStage lifecycleStage = ExperimentStage.active;
  string[] tags;

  string effectiveArtifactLocation() const {
    return artifactLocation.length ? artifactLocation : "dbfs:/databricks/mlflow-tracking/" ~ id.value;
  }

  void validate() const {
    requireId(id.value, "experimentId");
    requireId(workspaceId.value, "workspaceId");
    requireText(name, "name");
    requireWorkspacePath(name, "name");
    requireMaxLength(description, 2000, "description");
    requireOptionalStorageLocation(artifactLocation, "artifactLocation");
    requireTags(tags);
  }
}

///
unittest {
  MlExperiment e;
  e.id = MlExperimentId("churn");
  e.workspaceId = WorkspaceId("w");
  e.name = "/Users/ada/churn";
  e.validate();
  assert(e.effectiveArtifactLocation == "dbfs:/databricks/mlflow-tracking/churn");
  e.name = "churn";
  assert(failsWith(DbxErrorKind.invalid, () { e.validate(); }));
}
