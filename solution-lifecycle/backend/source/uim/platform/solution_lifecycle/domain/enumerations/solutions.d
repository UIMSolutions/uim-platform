/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Values of the solution lifecycle model: solutions (MTAs), their
/// modules, the asynchronous operations and the subscriptions.
module uim.platform.solution_lifecycle.domain.enumerations.solutions;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// standard: used by the own tenant only; provided: other tenants may subscribe.
enum SolutionType : string {
  standard = "standard",
  provided = "provided"
}

enum MtaStatus : string {
  deploying = "deploying", /// first deployment is running
  deployed = "deployed",
  updating = "updating",
  deleting = "deleting", /// undeployment is running
  failed = "failed" /// the last operation failed (or the first deployment was aborted)
}

enum ModuleState : string {
  started = "started",
  stopped = "stopped",
  starting = "starting",
  stopping = "stopping",
  failed = "failed",
  unknown = "unknown"
}

enum OperationType : string {
  deploy = "deploy",
  update = "update",
  undeploy = "undeploy",
  subscribe = "subscribe",
  unsubscribe = "unsubscribe"
}

enum OperationStatus : string {
  queued = "queued",
  running = "running",
  finished = "finished",
  failed = "failed",
  aborted = "aborted"
}

enum SubscriptionStatus : string {
  subscribing = "subscribing",
  subscribed = "subscribed",
  unsubscribing = "unsubscribing",
  failed = "failed"
}

/// Is an operation of this status still to be advanced?
bool isActive(OperationStatus s) pure nothrow @nogc {
  return s == OperationStatus.queued || s == OperationStatus.running;
}

/// Does an operation of this type work on a subscription (else on a solution)?
bool isSubscriptionOperation(OperationType t) pure nothrow @nogc {
  return t == OperationType.subscribe || t == OperationType.unsubscribe;
}

/// The status of a solution while an operation of the type runs.
MtaStatus busyStatusOf(OperationType t) pure {
  switch (t) {
  case OperationType.update:
    return MtaStatus.updating;
  case OperationType.undeploy:
    return MtaStatus.deleting;
  default:
    return MtaStatus.deploying;
  }
}

///
unittest {
  assert(isActive(OperationStatus.queued) && isActive(OperationStatus.running) && !isActive(OperationStatus.aborted));
  assert(isSubscriptionOperation(OperationType.unsubscribe) && !isSubscriptionOperation(OperationType.undeploy));
  assert(busyStatusOf(OperationType.update) == MtaStatus.updating && busyStatusOf(OperationType.deploy) == MtaStatus.deploying);
}
