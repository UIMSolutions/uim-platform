/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action): bindings revoked
/// more than bindingRetentionDays ago and audit log entries beyond
/// logRetentionDays are purged.
module uim.platform.private_link.application.usecases.housekeeping;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : PrivateLinkInteractor, IHousekeeping {
  this(PrivateLinkRepositories repos, IClock clock, IAuditTrail audit, IPrivateLinkUnitOfWork unitOfWork, PrivateLinkPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      auto cutoff = plusDays(at, -policy.bindingRetentionDays);
      foreach (b; repos.bindings.findAll(t))
        if (!b.isActive && b.revokedAt < cutoff && repos.bindings.removeById(t, b.id))
          r.bindings++;
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
