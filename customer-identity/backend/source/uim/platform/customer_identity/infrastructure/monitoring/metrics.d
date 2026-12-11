/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Process wide counters of the housekeeping worker (exposed by /health).
module uim.platform.customer_identity.infrastructure.monitoring.metrics;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

class HousekeepingMetrics {
  long runs; /// worker runs
  HousekeepingResult totals; /// summed results of all runs
  long errors; /// unexpected errors of the worker
  long lastRunAt; /// std time

  void record(const HousekeepingResult r, long at) {
    runs++;
    totals.add(r);
    lastRunAt = at;
  }

  Json toJson() const {
    auto j = Json.emptyObject;
    j["runs"] = runs;
    j["totals"] = resultJson(totals);
    j["errors"] = errors;
    j["lastRunAt"] = isoTimeText(lastRunAt);
    return j;
  }
}

///
unittest {
  auto m = new HousekeepingMetrics;
  m.record(HousekeepingResult(5, 3, 2, 0, 4), 0);
  m.record(HousekeepingResult(1, 0, 0, 0, 2), 0);
  assert(m.runs == 2 && m.toJson()["totals"]["logEntries"].get!long == 6 && m.totals.expiredSessions == 6);
}
