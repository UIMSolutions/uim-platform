/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action), in one batch:
///
///   1. the evaluations counted in memory are added to the counters of
///      their flags and rules (without changing updatedAt/By: counting is
///      no change)
///   2. audit log entries beyond the log retention are purged
///   3. temporary flags past their expiry are counted (the notifications
///      report them; flags are never switched automatically)
module uim.platform.feature_flags.application.usecases.housekeeping;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : FflInteractor, IHousekeeping {
  protected IEvaluationCounter counter;

  this(FflRepositories repos, IClock clock, IAuditTrail audit, IFflUnitOfWork unitOfWork, FflPolicy policy,
    IEvaluationCounter counter) {
    super(repos, clock, audit, unitOfWork, policy);
    this.counter = counter;
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    auto tallies = counter.drain(t);
    batch(() {
      flush(t, tallies, r);
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    r.expiredFlags = repos.flags.findAll(t).count!(f => f.isExpiredAt(at));
    if (r.logEntries > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }

  protected void flush(TenantId t, EvaluationTally[] tallies, ref HousekeepingResult r) {
    foreach (tally; tallies) {
      auto flag = repos.flags.findById(t, FlagId(tally.flagId));
      if (flag.isNull)
        continue; // deleted meanwhile
      flag.evaluationCount += tally.count;
      if (tally.lastAt > flag.lastEvaluatedAt)
        flag.lastEvaluatedAt = tally.lastAt;
      repos.flags.save(flag);
      r.flushedFlags++;
      r.flushedEvaluations += tally.count;
      foreach (ruleId, matches; tally.ruleMatches) {
        auto rule = repos.rules.findById(t, RuleId(ruleId));
        if (rule.isNull)
          continue;
        rule.matchedCount += matches;
        auto last = tally.ruleLastAt.get(ruleId, 0);
        if (last > rule.lastMatchedAt)
          rule.lastMatchedAt = last;
        repos.rules.save(rule);
      }
    }
  }
}
