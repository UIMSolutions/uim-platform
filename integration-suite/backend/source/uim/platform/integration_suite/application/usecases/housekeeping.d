/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action):
///
///   1. message logs beyond messageRetentionDays are purged
///   2. queues whose last event is older than their retention are emptied
///      (the events expired)
///   3. audit log entries beyond the log retention are purged
module uim.platform.integration_suite.application.usecases.housekeeping;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : IsuInteractor, IHousekeeping {
  this(IsuRepositories repos, IClock clock, IAuditTrail audit, IIsuUnitOfWork unitOfWork, IsuPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      if (policy.messageRetentionDays > 0)
        r.purgedMessages = repos.messages.removeBefore(t, plusDays(at, -policy.messageRetentionDays));
      foreach (q; repos.queues.findAll(t))
        if (q.messageCount > 0 && q.lastEnqueuedAt > 0 && q.lastEnqueuedAt < plusSeconds(at, -q.retentionHours * 3600)) {
          r.expiredEvents += q.messageCount;
          q.discardedTotal += q.messageCount;
          q.messageCount = 0;
          stampUpdated(q, actor, at);
          repos.queues.save(q);
        }
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
