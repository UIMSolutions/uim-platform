/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The life cycle of a job run:
///
///   queued ──▶ running ──▶ succeeded | failed | timedOut
///   queued | running ──cancel──▶ cancelled
///   queued ──▶ skipped
///
/// succeeded, failed, timedOut, cancelled and skipped are final. A failed or
/// timed-out run can be retried (a new run with attempt + 1) while its
/// attempt does not exceed the maxRetries of the job. Runs wait (queued)
/// while the job has maxConcurrentRuns running runs.
module uim.platform.databricks.domain.services.runs;

import uim.platform.databricks;

mixin(ShowModule!());

@safe:

bool isFinalState(RunState s) pure {
  return s != RunState.queued && s != RunState.running;
}

bool canTransition(RunState from, RunState to) pure {
  final switch (from) {
  case RunState.queued:
    return to == RunState.running || to == RunState.cancelled || to == RunState.skipped;
  case RunState.running:
    return to == RunState.succeeded || to == RunState.failed || to == RunState.timedOut || to == RunState.cancelled;
  case RunState.succeeded:
  case RunState.failed:
  case RunState.timedOut:
  case RunState.cancelled:
  case RunState.skipped:
    return false;
  }
}

/// The states an executor (or an operator) may report.
enum RunState[] reportableStates = [
    RunState.running, RunState.succeeded, RunState.failed, RunState.timedOut, RunState.skipped
  ];

/// Move a run to a new state (throws ruleViolation); keeps the time stamps
/// and the message consistent.
void transition(ref JobRun r, RunState to, long now, string message = "") {
  if (!canTransition(r.state, to))
    throw DbxException.ruleViolation("rule.runTransition", cast(string) r.state, cast(string) to);
  if (to == RunState.running)
    r.startedAt = now;
  else
    r.endedAt = now;
  if (message.strip.length)
    r.stateMessage = message.strip.length > 2000 ? message.strip[0 .. 2000] : message.strip;
  r.state = to;
}

/// May the run be retried (failed or timed out, attempts left)?
void requireRetryable(const JobRun r, int maxRetries) {
  if (r.state != RunState.failed && r.state != RunState.timedOut)
    throw DbxException.ruleViolation("rule.retryState", r.id.value, cast(string) r.state);
  if (r.attempt > maxRetries)
    throw DbxException.ruleViolation("rule.retryLimit", r.id.value, maxRetries.to!string);
}

/// Running longer than the timeout of the job (0 = none)?
bool isOverdue(const JobRun r, int timeoutSeconds, long now) pure {
  return r.state == RunState.running && timeoutSeconds > 0 && r.startedAt > 0
    && plusSeconds(r.startedAt, timeoutSeconds) < now;
}

///
unittest {
  JobRun r;
  r.id = JobRunId("r");
  transition(r, RunState.running, 10);
  assert(r.startedAt == 10 && !isFinalState(r.state));
  assert(isOverdue(r, 1, plusSeconds(10, 2)) && !isOverdue(r, 0, long.max));
  transition(r, RunState.failed, 20, "OutOfMemoryError");
  assert(r.endedAt == 20 && r.stateMessage == "OutOfMemoryError" && isFinalState(r.state));
  assert(failsWith(DbxErrorKind.ruleViolation, () { transition(r, RunState.running, 21); }), "final");
  requireRetryable(r, 1);
  r.attempt = 2;
  assert(failsWith(DbxErrorKind.ruleViolation, () { requireRetryable(r, 1); }), "limit");
  JobRun q;
  transition(q, RunState.cancelled, 5);
  assert(failsWith(DbxErrorKind.ruleViolation, () { requireRetryable(q, 9); }));
  assert(!canTransition(RunState.queued, RunState.succeeded));
}
