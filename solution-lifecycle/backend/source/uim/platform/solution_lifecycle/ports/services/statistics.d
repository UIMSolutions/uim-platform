/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.solution_lifecycle.ports.services.statistics;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

struct SolutionLifecycleStatistics {
  TenantId tenantId;
  long archives;
  long solutions;
  long deployedSolutions;
  long failedSolutions;
  long busySolutions; /// deploying, updating or being undeployed
  long providedSolutions; /// other tenants may subscribe
  long modules; /// running modules of all solutions
  long updatesAvailable; /// solutions with a newer archive
  long subscriptions;
  long activeSubscriptions;
  long operations;
  long runningOperations; /// queued or running
  long operationsLast24h;
  long finishedLast24h;
  long failedLast24h;
  long successPercent; /// finished of all finished and failed operations
  long avgDurationSeconds; /// of the finished operations
  long solutionQuota; /// 0 = unlimited
  long subscriptionQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and operation entries of the audit log
  long logEntriesLast24h;
  long logWarningsLast24h;
}

interface ISolutionLifecycleStatisticsService {
  SolutionLifecycleStatistics compute(TenantId t);
}
