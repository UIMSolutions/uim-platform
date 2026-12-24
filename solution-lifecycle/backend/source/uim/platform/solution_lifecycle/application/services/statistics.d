/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.solution_lifecycle.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// The numeric members of SolutionLifecycleStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!SolutionLifecycleStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class SolutionLifecycleStatisticsService : ISolutionLifecycleStatisticsService {
  protected SolutionLifecycleRepositories repos;
  protected IClock clock;
  protected SolutionLifecyclePolicy policy;

  this(SolutionLifecycleRepositories repos, IClock clock, SolutionLifecyclePolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  SolutionLifecycleStatistics compute(TenantId t) {
    SolutionLifecycleStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    auto archives = repos.archives.findAll(t);
    s.archives = archives.length;
    foreach (m; repos.solutions.findAll(t)) {
      s.solutions++;
      s.modules += m.modules.length;
      if (m.status == MtaStatus.deployed)
        s.deployedSolutions++;
      else if (m.status == MtaStatus.failed)
        s.failedSolutions++;
      else
        s.busySolutions++;
      if (m.solutionType == SolutionType.provided)
        s.providedSolutions++;
      if (m.isRunning && !updateFor(m, archives).isNull)
        s.updatesAvailable++;
    }
    foreach (x; repos.subscriptions.findAll(t)) {
      s.subscriptions++;
      if (x.status == SubscriptionStatus.subscribed)
        s.activeSubscriptions++;
    }
    long finished, failed, seconds;
    foreach (o; repos.operations.findAll(t)) {
      s.operations++;
      if (o.startedAt >= since)
        s.operationsLast24h++;
      if (o.isActive)
        s.runningOperations++;
      else if (o.status == OperationStatus.finished) {
        finished++;
        seconds += o.durationSeconds(now);
        if (o.finishedAt >= since)
          s.finishedLast24h++;
      } else if (o.status == OperationStatus.failed) {
        failed++;
        if (o.finishedAt >= since)
          s.failedLast24h++;
      }
    }
    if (finished + failed > 0)
      s.successPercent = finished * 100 / (finished + failed);
    if (finished > 0)
      s.avgDurationSeconds = seconds / finished;
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        s.solutionQuota = entry.quota.solutions;
        s.subscriptionQuota = entry.quota.subscriptions;
      }
    } else
      foreach (e; repos.tenants.findAll(provider)) {
        s.tenants++;
        if (!e.isActive)
          s.suspendedTenants++;
      }
    auto users = repos.users.findAll(t);
    s.users = users.length;
    s.lockedUsers = users.count!(u => u.isLockedAt(now));
    s.roles = repos.roles.countAll(t);
    foreach (e; repos.logs.findSince(t, since))
      if (e.category == LogCategory.configuration || e.category == LogCategory.operation)
        s.changesLast24h++;
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.logWarningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames[0] == "archives" && statisticNames.canFind("subscriptionQuota") && !statisticNames.canFind("tenantId"));
}
