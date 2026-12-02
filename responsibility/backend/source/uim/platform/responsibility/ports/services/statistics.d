/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.responsibility.ports.services.statistics;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct RspStatistics {
  TenantId tenantId;
  long workspaces;
  long runningWorkspaces;
  long clusters;
  long runningClusters;
  long activeWorkers; /// workers of active clusters
  long warehouses;
  long runningWarehouses;
  long notebooks;
  long jobs;
  long scheduledJobs;
  long pausedJobs;
  long runs;
  long activeRuns; /// queued or running
  long succeededRunsLast24h;
  long failedRunsLast24h; /// failed or timed out
  long tables;
  long dataProducts;
  long availableDataProducts;
  long experiments;
  long models;
  long productionModels;
  long users;
  long lockedUsers;
  long roles;
  long logEntriesLast24h;
  long warningsLast24h;
}

interface IRspStatisticsService {
  RspStatistics compute(TenantId t);
}
