/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Process wide counters of the housekeeping worker (exposed by /health).
module uim.platform.responsibility.infrastructure.monitoring.metrics;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

class HousekeepingMetrics {
  long runs; /// worker runs
  long purgedLogEntries;
  long purgedDeterminationLogs;
  long expiredMembers;
  long expiredDefinitions;
  long errors; /// unexpected errors of the worker
  long lastRunAt; /// std time

  void record(const HousekeepingResult r, long at) {
    runs++;
    purgedLogEntries += r.logEntries;
    purgedDeterminationLogs += r.determinationLogs;
    expiredMembers += r.expiredMembers;
    expiredDefinitions += r.expiredDefinitions;
    lastRunAt = at;
  }

  Json toJson() const {
    auto j = Json.emptyObject;
    j["runs"] = runs;
    j["purgedLogEntries"] = purgedLogEntries;
    j["purgedDeterminationLogs"] = purgedDeterminationLogs;
    j["expiredMembers"] = expiredMembers;
    j["expiredDefinitions"] = expiredDefinitions;
    j["errors"] = errors;
    j["lastRunAt"] = isoTimeText(lastRunAt);
    return j;
  }
}

///
unittest {
  auto m = new HousekeepingMetrics;
  m.record(HousekeepingResult(5, 2, 1, 3), 0);
  assert(m.runs == 1 && m.toJson()["purgedLogEntries"].get!long == 5 && m.expiredDefinitions == 3);
}
