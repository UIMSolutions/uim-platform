/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Periodic work of a tenant: removes the dropped databases whose time travel
/// has ended, the provisioning requests finished more than requestRetentionDays
/// ago and the audit log entries beyond logRetentionDays.
module uim.platform.snowflake.application.usecases.housekeeping;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : SnowflakeInteractor, IHousekeeping {
  this(SnowflakeRepositories repos, IClock clock, IAuditTrail audit, ISnowflakeUnitOfWork unitOfWork, SnowflakePolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      foreach (d; repos.databases.findAll(t))
        if (d.isExpired(at) && repos.databases.removeById(t, d.id))
          r.databases++;
      auto cutoff = plusDays(at, -policy.requestRetentionDays);
      foreach (q; repos.requests.findAll(t))
        if (q.status.isFinished && q.completedAt < cutoff && repos.requests.removeById(t, q.id))
          r.requests++;
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
