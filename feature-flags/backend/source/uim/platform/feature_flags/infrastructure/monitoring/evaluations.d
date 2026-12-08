/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// In-memory evaluation counters (IEvaluationCounter) of this process. The
/// housekeeping drains them into the storage; counts of a process that ends
/// before the next run are lost (at most housekeepingIntervalSeconds).
module uim.platform.feature_flags.infrastructure.monitoring.evaluations;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

class MemoryEvaluationCounter : IEvaluationCounter {
  private EvaluationTally[string][string] tallies; /// tenant → flag → tally
  private long[string] totals; /// tenant → evaluations since start

  void record(TenantId t, string flagId, string ruleId, long at) nothrow {
    try {
      auto byFlag = t.value in tallies;
      if (byFlag is null) {
        tallies[t.value] = null;
        byFlag = t.value in tallies;
      }
      auto tally = flagId in *byFlag;
      if (tally is null) {
        (*byFlag)[flagId] = EvaluationTally(flagId);
        tally = flagId in *byFlag;
      }
      tally.count++;
      if (at > tally.lastAt)
        tally.lastAt = at;
      if (ruleId.length) {
        tally.ruleMatches[ruleId] = tally.ruleMatches.get(ruleId, 0) + 1;
        if (at > tally.ruleLastAt.get(ruleId, 0))
          tally.ruleLastAt[ruleId] = at;
      }
      totals[t.value] = totals.get(t.value, 0) + 1;
    } catch (Exception) {
      // counting must never break an evaluation
    }
  }

  EvaluationTally pending(TenantId t, string flagId) {
    if (auto byFlag = t.value in tallies)
      if (auto tally = flagId in *byFlag)
        return *tally;
    return EvaluationTally(flagId);
  }

  EvaluationTally[] drain(TenantId t) {
    EvaluationTally[] result;
    if (auto byFlag = t.value in tallies) {
      result = byFlag.values;
      tallies.remove(t.value);
    }
    return result;
  }

  long total(TenantId t) {
    return totals.get(t.value, 0);
  }

  string[] tenants() {
    return tallies.keys.sort.array;
  }
}

///
unittest {
  auto c = new MemoryEvaluationCounter;
  auto t = TenantId("t");
  c.record(t, "f1", "r1", 10);
  c.record(t, "f1", "", 20);
  c.record(t, "f2", "r2", 5);
  c.record(TenantId("other"), "f1", "", 1);
  auto p = c.pending(t, "f1");
  assert(p.count == 2 && p.lastAt == 20 && p.ruleMatches["r1"] == 1 && p.ruleLastAt["r1"] == 10);
  assert(c.pending(t, "nope").count == 0);
  assert(c.tenants == ["other", "t"]);
  auto drained = c.drain(t);
  assert(drained.length == 2 && c.drain(t).length == 0 && c.pending(t, "f1").count == 0);
  assert(c.total(t) == 3 && c.pending(TenantId("other"), "f1").count == 1 && c.tenants == ["other"]);
}
