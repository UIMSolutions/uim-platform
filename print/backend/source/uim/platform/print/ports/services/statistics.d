/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.print.ports.services.statistics;

import uim.platform.print;

mixin(ShowModule!());

@safe:

struct PrtStatistics {
  TenantId tenantId;
  long queues;
  long activeQueues;
  long pausedQueues;
  long printers;
  long onlinePrinters;
  long unavailablePrinters; /// offline, error or maintenance
  long clients;
  long activeClients;
  long documents;
  long documentBytes;
  long tasks;
  long pendingTasks;
  long inProgressTasks; /// fetched or processing
  long printedTasks;
  long failedTasks;
  long cancelledTasks;
  long printedLast24h;
  long users;
  long lockedUsers;
  long roles;
  long logEntriesLast24h;
  long warningsLast24h;
}

interface IPrtStatisticsService {
  PrtStatistics compute(TenantId t);
}
