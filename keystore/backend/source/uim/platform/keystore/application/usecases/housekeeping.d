/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action):
///
///   1. key entries past their validity or within certificateWarningDays
///      are counted (the notifications report them)
///   2. audit log entries beyond the log retention are purged
module uim.platform.keystore.application.usecases.housekeeping;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : KstInteractor, IHousekeeping {
  this(KstRepositories repos, IClock clock, IAuditTrail audit, IKstUnitOfWork unitOfWork, KstPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    foreach (e; repos.entries.findAll(t)) {
      auto s = e.statusAt(at, policy.certificateWarningDays);
      if (s == ValidityStatus.expired)
        r.expiredEntries++;
      else if (s == ValidityStatus.expiring)
        r.expiringEntries++;
    }
    batch(() { r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays)); });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
