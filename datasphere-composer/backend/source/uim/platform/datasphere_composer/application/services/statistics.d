/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.datasphere_composer.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// The numeric members of ComposerStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!ComposerStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class ComposerStatisticsService : IComposerStatisticsService {
  protected ComposerRepositories repos;
  protected IClock clock;
  protected ComposerPolicy policy;

  this(ComposerRepositories repos, IClock clock, ComposerPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  ComposerStatistics compute(TenantId t) {
    ComposerStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    CompositionInput input;
    input.providers = repos.providers.findAll(t);
    input.products = repos.products.findAll(t);
    input.configs = repos.configs.findAll(t);
    input.mappings = repos.mappings.findAll(t);
    input.rules = repos.rules.findAll(t);
    input.recordCounts = repos.records.countsByProduct(t);
    s.providers = input.providers.length;
    s.activeProviders = input.providers.count!(p => p.isActive);
    s.dataProducts = input.products.length;
    s.enabledDataProducts = input.products.count!(p => p.feedsComposition);
    s.rules = input.rules.length;
    s.activeRules = input.rules.count!(r => r.active);
    s.configs = input.configs.length;
    s.mappings = input.mappings.length;
    foreach (n; input.recordCounts.byValue)
      s.sourceRecords += n;
    s.findings = planComposition(input).findings.length;
    foreach (p; repos.profiles.findAll(t)) {
      s.profiles++;
      if (p.mergedRecords > 1)
        s.mergedProfiles++;
    }
    auto runs = repos.runs.findAll(t);
    runs.sort!((a, b) => a.startedAt < b.startedAt);
    foreach (run; runs) {
      s.runs++;
      if (run.succeeded)
        s.mergeRatePercent = run.mergeRatePercent;
      if (run.startedAt < since)
        continue;
      s.runsLast24h++;
      if (!run.succeeded)
        s.failedRunsLast24h++;
    }
    s.successRatePercent = s.runsLast24h ? (s.runsLast24h - s.failedRunsLast24h) * 100 / s.runsLast24h : 0;
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        s.productQuota = entry.quota.dataProducts;
        s.runQuota = entry.quota.runsPerDay;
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
  assert(statisticNames[0] == "providers" && statisticNames.canFind("runQuota") && !statisticNames.canFind("tenantId"));
}
