/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.abap_compiler.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

/// The numeric members of AbapStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!AbapStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class AbapStatisticsService : IAbapStatisticsService {
  protected AbapRepositories repos;
  protected IClock clock;
  protected AbapPolicy policy;

  this(AbapRepositories repos, IClock clock, AbapPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  AbapStatistics compute(TenantId t) {
    AbapStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (p; repos.programs.findAll(t)) {
      s.programs++;
      if (p.programType == ProgramType.report)
        s.reports++;
      else if (p.programType == ProgramType.classPool)
        s.classPools++;
      else
        s.otherPrograms++;
      s.sourceLines += p.sourceLines;
      final switch (p.compileState) {
      case CompileState.succeeded:
        s.compiledPrograms++;
        break;
      case CompileState.failed:
        s.failedPrograms++;
        break;
      case CompileState.notCompiled:
        s.notCompiledPrograms++;
        break;
      }
    }
    foreach (j; repos.jobs.findAll(t)) {
      s.jobs++;
      if (j.startedAt < since)
        continue;
      s.jobsLast24h++;
      if (!j.succeeded)
        s.failedJobsLast24h++;
      s.errorsLast24h += j.errors;
      s.warningsLast24h += j.warnings;
    }
    s.successRatePercent = s.jobsLast24h ? (s.jobsLast24h - s.failedJobsLast24h) * 100 / s.jobsLast24h : 0;
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        s.programQuota = entry.quota.programs;
        s.compilationQuota = entry.quota.compilationsPerDay;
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
      if (e.category == LogCategory.development || e.category == LogCategory.operation)
        s.changesLast24h++;
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.logWarningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 24 && statisticNames[0] == "programs");
}
