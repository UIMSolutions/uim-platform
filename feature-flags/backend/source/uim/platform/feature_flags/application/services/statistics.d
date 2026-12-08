/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.feature_flags.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

/// The numeric members of FflStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!FflStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class FflStatisticsService : IFflStatisticsService {
  protected FflRepositories repos;
  protected IClock clock;
  protected IEvaluationCounter counter;

  this(FflRepositories repos, IClock clock, IEvaluationCounter counter) {
    this.repos = repos;
    this.clock = clock;
    this.counter = counter;
  }

  FflStatistics compute(TenantId t) {
    FflStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (i; repos.instances.findAll(t)) {
      s.instances++;
      if (isProduction(i.environment))
        s.productionInstances++;
    }
    foreach (f; repos.flags.findAll(t)) {
      s.flags++;
      final switch (f.state) {
      case FlagState.enabled:
        s.enabledFlags++;
        break;
      case FlagState.disabled:
        s.disabledFlags++;
        break;
      case FlagState.archived:
        s.archivedFlags++;
        break;
      }
      if (f.isTemporary && !f.isArchived)
        s.temporaryFlags++;
      if (f.isExpiredAt(now))
        s.expiredFlags++;
      auto evaluations = f.evaluationCount + counter.pending(t, f.id.value).count;
      if (f.isEnabled && evaluations == 0)
        s.unusedFlags++;
      s.evaluations += evaluations;
    }
    s.rules = repos.rules.countAll(t);
    auto users = repos.users.findAll(t);
    s.users = users.length;
    s.lockedUsers = users.count!(u => u.isLockedAt(now));
    s.roles = repos.roles.countAll(t);
    foreach (e; repos.logs.findSince(t, since))
      if (e.category == LogCategory.configuration || e.category == LogCategory.operation)
        s.changesLast24h++;
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.warningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 17 && statisticNames[0] == "instances");
}
