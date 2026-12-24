/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An asynchronous operation on a solution or a subscription. Active
/// operations (queued, running) are advanced by the worker or by polling;
/// the effect on the solution is applied when the operation finishes.
module uim.platform.solution_lifecycle.domain.entities.mta_operation;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// Most log lines kept per operation (the oldest are dropped).
enum size_t maxLogLines = 200;

struct MtaOperation {
  mixin TenantEntity!MtaOperationId;

  OperationType operationType = OperationType.deploy;
  OperationStatus status = OperationStatus.queued;
  MtaId solutionId; /// the solution it works on (deploy, update, undeploy)
  MtaSubscriptionId subscriptionId; /// the subscription it works on (subscribe, unsubscribe)
  MtaArchiveId archiveId; /// deploy, update
  string mtaId;
  string mtaVersion; /// the version it deploys (or removes, or subscribes to)
  string previousVersion; /// the version before (update)
  string previousStatus; /// status of the solution or subscription before, restored on abort
  string extensionDescriptor;
  int progressPercent;
  string progressMessage;
  string errorMessage;
  string[] logLines; /// "2026-06-01T10:00:00Z message"
  long startedAt;
  long finishedAt;

  bool isActive() const {
    return .isActive(status);
  }

  /// Append a line to the log.
  void log(string message, long now) {
    logLines ~= isoTimeText(now) ~ " " ~ message;
    if (logLines.length > maxLogLines)
      logLines = logLines[$ - maxLogLines .. $].dup;
  }

  /// End the operation.
  void close(OperationStatus result, string message, long now) {
    status = result;
    progressMessage = message;
    if (result == OperationStatus.finished)
      progressPercent = 100;
    else
      errorMessage = message;
    finishedAt = now;
    log(message, now);
  }

  /// Seconds from start to end (up to now while active).
  long durationSeconds(long now) const {
    auto end = finishedAt > 0 ? finishedAt : now;
    return startedAt > 0 && end > startedAt ? (end - startedAt) / hnsecsPerSecondL : 0;
  }
}

///
unittest {
  MtaOperation o;
  auto t = parseIsoTime("2026-06-01T10:00:00Z");
  o.startedAt = t;
  assert(o.isActive && o.durationSeconds(plusSeconds(t, 5)) == 5);
  foreach (i; 0 .. maxLogLines + 5)
    o.log("line " ~ i.to!string, t);
  assert(o.logLines.length == maxLogLines && o.logLines[$ - 1] == "2026-06-01T10:00:00Z line 204");
  o.close(OperationStatus.failed, "no memory", plusSeconds(t, 9));
  assert(!o.isActive && o.errorMessage == "no memory" && o.durationSeconds(0) == 9 && o.progressPercent == 0);
}
