/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The life cycle of a print task:
///
///   pending ──fetch──▶ fetched ──▶ processing ──▶ printed
///      ▲                  │  │          │
///      │                  │  └──────────┴──▶ failed ──retry──▶ pending
///      └──── release ─────┘
///   pending | fetched | processing | failed ──cancel──▶ cancelled
///
/// printed and cancelled are final. A failed task can be retried while its
/// retry count is below the maxRetries of its queue.
module uim.platform.print.domain.services.lifecycle;

import uim.platform.print;

mixin(ShowModule!());

@safe:

/// Tasks that still need work (they block deleting their queue or document).
bool isOpenStatus(PrintTaskStatus s) pure {
  return s == PrintTaskStatus.pending || s == PrintTaskStatus.fetched || s == PrintTaskStatus.processing;
}

/// printed, failed or cancelled.
bool isFinishedStatus(PrintTaskStatus s) pure {
  return !isOpenStatus(s);
}

/// The allowed transitions.
bool canTransition(PrintTaskStatus from, PrintTaskStatus to) pure {
  final switch (from) {
  case PrintTaskStatus.pending:
    return to == PrintTaskStatus.fetched || to == PrintTaskStatus.cancelled;
  case PrintTaskStatus.fetched:
    return to == PrintTaskStatus.processing || to == PrintTaskStatus.printed || to == PrintTaskStatus.failed
      || to == PrintTaskStatus.pending || to == PrintTaskStatus.cancelled;
  case PrintTaskStatus.processing:
    return to == PrintTaskStatus.printed || to == PrintTaskStatus.failed || to == PrintTaskStatus.cancelled;
  case PrintTaskStatus.failed:
    return to == PrintTaskStatus.pending || to == PrintTaskStatus.cancelled;
  case PrintTaskStatus.printed:
  case PrintTaskStatus.cancelled:
    return false;
  }
}

/// The statuses a print client may report for a fetched task.
enum PrintTaskStatus[] reportableStatuses = [
    PrintTaskStatus.processing, PrintTaskStatus.printed, PrintTaskStatus.failed, PrintTaskStatus.pending
  ];

/// Move a task to a new status (throws ruleViolation); keeps the time
/// stamps and the error message consistent. `pending` from failed counts as
/// a retry (limit: maxRetries of the queue).
void transition(ref PrintTask t, PrintTaskStatus to, long now, string errorMessage = "", int maxRetries = int.max) {
  if (!canTransition(t.status, to))
    throw PrtException.ruleViolation("rule.transition", cast(string) t.status, cast(string) to);
  final switch (to) {
  case PrintTaskStatus.pending:
    if (t.status == PrintTaskStatus.failed) {
      if (t.retryCount >= maxRetries)
        throw PrtException.ruleViolation("rule.retryLimit", t.id.value, maxRetries.to!string);
      t.retryCount++;
    }
    t.clientId = "";
    t.fetchedAt = 0;
    t.finishedAt = 0;
    t.errorMessage = "";
    break;
  case PrintTaskStatus.fetched:
    t.fetchedAt = now;
    break;
  case PrintTaskStatus.processing:
    break;
  case PrintTaskStatus.printed:
    t.finishedAt = now;
    t.errorMessage = "";
    break;
  case PrintTaskStatus.failed:
    t.finishedAt = now;
    t.errorMessage = errorMessage.strip.length ? errorMessage.strip : t.errorMessage;
    break;
  case PrintTaskStatus.cancelled:
    t.finishedAt = now;
    break;
  }
  t.status = to;
}

///
unittest {
  PrintTask t;
  t.id = PrintTaskId("t");
  transition(t, PrintTaskStatus.fetched, 10);
  assert(t.fetchedAt == 10);
  transition(t, PrintTaskStatus.processing, 11);
  transition(t, PrintTaskStatus.failed, 12, "paper jam");
  assert(t.finishedAt == 12 && t.errorMessage == "paper jam" && !isOpenStatus(t.status));
  transition(t, PrintTaskStatus.pending, 13, "", 1);
  assert(t.retryCount == 1 && t.errorMessage == "" && t.fetchedAt == 0);
  transition(t, PrintTaskStatus.fetched, 14);
  transition(t, PrintTaskStatus.failed, 15);
  assert(failsWith(PrtErrorKind.ruleViolation, () { transition(t, PrintTaskStatus.pending, 16, "", 1); }), "retry limit");
  transition(t, PrintTaskStatus.cancelled, 17);
  assert(failsWith(PrtErrorKind.ruleViolation, () { transition(t, PrintTaskStatus.pending, 18); }), "final");
  assert(!canTransition(PrintTaskStatus.pending, PrintTaskStatus.printed));
  assert(canTransition(PrintTaskStatus.fetched, PrintTaskStatus.pending), "release");
}
