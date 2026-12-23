/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action): old builds
/// beyond jobRetentionDays and audit log entries beyond logRetentionDays
/// are purged.
module uim.platform.build_apps.application.usecases.housekeeping;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : BuildAppsInteractor, IHousekeeping {
  this(BuildAppsRepositories repos, IClock clock, IAuditTrail audit, IBuildAppsUnitOfWork unitOfWork, BuildAppsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      auto cutoff = plusDays(at, -policy.buildRetentionDays);
      bool[string] last;
      foreach (a; repos.applications.findAll(t))
        last[a.lastBuildId.value] = true;
      foreach (b; repos.builds.findAll(t))
        if (b.startedAt < cutoff && !b.isDeployed && b.id.value !in last && repos.builds.removeById(t, b.id))
          r.builds++;
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
