/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge and demo operations.
module uim.platform.responsibility.application.dtos.results;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

struct HousekeepingResult {
  long logEntries; /// audit log entries beyond the retention
  long runs; /// finished runs beyond the retention
  long timedOutRuns; /// running longer than the timeout of their job
  long terminatedClusters; /// idle longer than their auto termination
  long stoppedWarehouses; /// idle longer than their auto stop
}

struct SeedResult {
  long workspaces;
  long clusters;
  long warehouses;
  long notebooks;
  long jobs;
  long runs;
  long tables;
  long dataProducts;
  long experiments;
  long models;
}
