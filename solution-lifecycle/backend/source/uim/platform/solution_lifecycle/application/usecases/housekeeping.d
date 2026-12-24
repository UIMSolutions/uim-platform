/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action): operations that
/// ended more than operationRetentionDays ago — except the last one of an
/// existing solution or subscription — and audit log entries beyond
/// logRetentionDays are purged.
module uim.platform.solution_lifecycle.application.usecases.housekeeping;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : SolutionLifecycleInteractor, IHousekeeping {
  this(SolutionLifecycleRepositories repos, IClock clock, IAuditTrail audit, ISolutionLifecycleUnitOfWork unitOfWork, SolutionLifecyclePolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      auto cutoff = plusDays(at, -policy.operationRetentionDays);
      bool[string] kept;
      foreach (m; repos.solutions.findAll(t))
        kept[m.lastOperationId.value] = true;
      foreach (s; repos.subscriptions.findAll(t))
        kept[s.lastOperationId.value] = true;
      foreach (o; repos.operations.findAll(t))
        if (!o.isActive && o.finishedAt < cutoff && o.id.value !in kept && repos.operations.removeById(t, o.id))
          r.operations++;
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
