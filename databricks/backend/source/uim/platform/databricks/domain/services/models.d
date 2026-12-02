/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Stage transitions of registered models (MLflow model registry):
///
///   none ──▶ staging ──▶ production ──▶ archived
///     ▲         │  ▲          │            │
///     └─────────┘  └──────────┘ (rollback)  └──▶ none | staging (restore)
///
/// A model reaches production only from staging. Production and archiving
/// need the Operate scope; the owner moves between none and staging with
/// Develop. Registering a new version resets the stage to none.
module uim.platform.databricks.domain.services.models;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

bool canTransition(ModelStage from, ModelStage to) pure {
  if (from == to)
    return false;
  final switch (from) {
  case ModelStage.none_:
    return to == ModelStage.staging || to == ModelStage.archived;
  case ModelStage.staging:
    return to == ModelStage.production || to == ModelStage.none_ || to == ModelStage.archived;
  case ModelStage.production:
    return to == ModelStage.staging || to == ModelStage.archived;
  case ModelStage.archived:
    return to == ModelStage.none_ || to == ModelStage.staging;
  }
}

/// Production and archiving are operations decisions.
bool needsOperate(ModelStage from, ModelStage to) pure {
  return to == ModelStage.production || to == ModelStage.archived || from == ModelStage.production;
}

void transition(ref MlModel m, ModelStage to, long now) {
  if (!canTransition(m.stage, to))
    throw DbxException.ruleViolation("rule.stageTransition", cast(string) m.stage, cast(string) to);
  m.stage = to;
  m.stageChangedAt = now;
}

/// A new version of the model (from an artifact): version + 1, stage none.
void registerVersion(ref MlModel m, string source, long now) {
  m.latestVersion++;
  if (source.strip.length)
    m.source = source.strip;
  m.stage = ModelStage.none_;
  m.stageChangedAt = now;
}

///
unittest {
  MlModel m;
  assert(failsWith(DbxErrorKind.ruleViolation, () { transition(m, ModelStage.production, 1); }), "staging first");
  transition(m, ModelStage.staging, 2);
  assert(!needsOperate(ModelStage.none_, ModelStage.staging) && needsOperate(ModelStage.staging, ModelStage.production));
  transition(m, ModelStage.production, 3);
  assert(m.stage == ModelStage.production && m.stageChangedAt == 3);
  registerVersion(m, "runs:/abc/model", 4);
  assert(m.latestVersion == 2 && m.stage == ModelStage.none_ && m.source == "runs:/abc/model");
  assert(failsWith(DbxErrorKind.ruleViolation, () { transition(m, ModelStage.none_, 5); }), "no-op");
}
