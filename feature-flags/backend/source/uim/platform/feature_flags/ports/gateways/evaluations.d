/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven port of the evaluation counters. Evaluations are frequent (every
/// request of every application), so they are counted in memory and the
/// housekeeping writes the sums to the flags and rules — evaluating never
/// writes to the storage.
module uim.platform.feature_flags.ports.gateways.evaluations;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

/// The evaluations of a flag (and of its rules) since the last drain.
struct EvaluationTally {
  string flagId;
  long count;
  long lastAt; /// std time
  long[string] ruleMatches; /// rule id → matches
  long[string] ruleLastAt; /// rule id → last match (std time)
}

interface IEvaluationCounter {
  /// Count an evaluation (ruleId: the matching rule, "" if none).
  void record(TenantId t, string flagId, string ruleId, long at) nothrow;
  /// The evaluations not yet written of a flag (shown in lists before the next housekeeping).
  EvaluationTally pending(TenantId t, string flagId);
  /// Take the counted evaluations of a tenant (they are removed).
  EvaluationTally[] drain(TenantId t);
  /// Evaluations counted since the start of the process (KPI).
  long total(TenantId t);
  /// The tenants with evaluations not yet written.
  string[] tenants();
}
