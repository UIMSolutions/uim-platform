/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The deployer behind the operations: whatever really stages and starts
/// modules (e.g. the deploy service of a Cloud Foundry space). An operation
/// calls step repeatedly until it reports finished or failed.
module uim.platform.solution_lifecycle.ports.gateways.deployments;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// What one step achieved.
struct DeploymentStep {
  int progressPercent; /// overall progress after the step
  string message; /// what was done
  bool finished;
  string error; /// not empty: the operation failed
}

interface IDeploymentGateway {
  /// Continue the operation on the modules (of the archive or of the solution).
  DeploymentStep step(const MtaOperation operation, const MtaModule[] modules);
  /// The modules as they run after a finished deployment (state, URLs).
  MtaModule[] deployedModules(const MtaOperation operation, const MtaModule[] modules);
  /// Stop working on the operation.
  void cancel(const MtaOperation operation);
}
