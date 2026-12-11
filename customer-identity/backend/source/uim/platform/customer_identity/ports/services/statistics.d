/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.customer_identity.ports.services.statistics;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct CidStatistics {
  TenantId tenantId;
  long catalogs;
  long commands;
  long customCommands;
  long inputSets;
  long executions;
  long runningExecutions;
  long waitingExecutions; /// waiting for an approval
  long executionsLast24h;
  long succeededLast24h;
  long failedLast24h;
  long successRatePercent; /// finished executions of the last 30 days
  long meanDurationMs; /// succeeded executions of the last 30 days
  long schedules;
  long activeSchedules;
  long triggers;
  long activeTriggers;
  long accounts;
  long commandQuota; /// 0 = unlimited
  long executionQuota; /// per day
  long scheduleQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and operation entries of the audit log
  long logEntriesLast24h;
  long warningsLast24h;
}

interface ICidStatisticsService {
  CidStatistics compute(TenantId t);
}
