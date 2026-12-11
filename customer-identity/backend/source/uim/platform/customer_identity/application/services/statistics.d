/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.customer_identity.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// The numeric members of CidStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!CidStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class CidStatisticsService : ICidStatisticsService {
  protected CidRepositories repos;
  protected IClock clock;
  protected CidPolicy policy;

  this(CidRepositories repos, IClock clock, CidPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  CidStatistics compute(TenantId t) {
    CidStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    auto month = plusDays(now, -30);
    s.catalogs = repos.catalogs.countAll(t);
    foreach (c; repos.commands.findAll(t)) {
      s.commands++;
      if (!c.builtIn)
        s.customCommands++;
    }
    s.inputSets = repos.inputSets.countAll(t);
    long finished, succeeded, durationMs;
    foreach (e; repos.executions.findAll(t)) {
      s.executions++;
      if (e.status == ExecutionStatus.running)
        s.runningExecutions++;
      if (e.isWaiting)
        s.waitingExecutions++;
      if (e.startedAt >= since) {
        s.executionsLast24h++;
        if (e.status == ExecutionStatus.succeeded)
          s.succeededLast24h++;
        else if (e.isFinished)
          s.failedLast24h++;
      }
      if (e.isFinished && e.finishedAt >= month && e.status != ExecutionStatus.cancelled) {
        finished++;
        if (e.status == ExecutionStatus.succeeded) {
          succeeded++;
          durationMs += e.durationMsAt(now);
        }
      }
    }
    s.successRatePercent = finished ? succeeded * 100 / finished : 0;
    s.meanDurationMs = succeeded ? durationMs / succeeded : 0;
    foreach (x; repos.schedules.findAll(t)) {
      s.schedules++;
      if (x.isActive)
        s.activeSchedules++;
    }
    foreach (x; repos.triggers.findAll(t)) {
      s.triggers++;
      if (x.active)
        s.activeTriggers++;
    }
    s.accounts = repos.accounts.countAll(t);
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        auto q = entry.quota;
        s.commandQuota = q.commands;
        s.executionQuota = q.executionsPerDay;
        s.scheduleQuota = q.schedules;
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
    s.warningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 28 && statisticNames[0] == "catalogs");
}
