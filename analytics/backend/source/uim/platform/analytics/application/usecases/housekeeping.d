/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action): the connections
/// that are not switched off are checked again (status active / error) and
/// audit log entries beyond logRetentionDays are purged.
module uim.platform.analytics.application.usecases.housekeeping;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : AnalyticsInteractor, IHousekeeping {
  protected ManageConnectionsUseCase connections;

  this(AnalyticsRepositories repos, IClock clock, IAuditTrail audit, IAnalyticsUnitOfWork unitOfWork, AnalyticsPolicy policy,
    ManageConnectionsUseCase connections) {
    super(repos, clock, audit, unitOfWork, policy);
    this.connections = connections;
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    auto due = plusSeconds(at, -policy.connectionCheckSeconds);
    batch(() {
      foreach (c; repos.connections.findAll(t)) {
        if (c.status == ConnectionStatus.inactive || c.lastCheckedAt > due)
          continue;
        r.checkedConnections++;
        if (!connections.recheck(t, c, actor).ok)
          r.failedConnections++;
      }
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.logEntries > 0 || r.failedConnections > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
