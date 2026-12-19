/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.integration_suite.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// The numeric members of IsuStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!IsuStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class IsuStatisticsService : IIsuStatisticsService {
  protected IsuRepositories repos;
  protected IClock clock;
  protected IsuPolicy policy;

  this(IsuRepositories repos, IClock clock, IsuPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  IsuStatistics compute(TenantId t) {
    IsuStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (p; repos.packages.findAll(t)) {
      s.packages++;
      if (p.status == PackageStatus.released)
        s.releasedPackages++;
    }
    foreach (f; repos.flows.findAll(t)) {
      s.flows++;
      if (f.isStarted)
        s.deployedFlows++;
      if (f.runtimeStatus == RuntimeStatus.error_)
        s.failedDeployments++;
      if (f.hasUndeployedChanges)
        s.flowsWithChanges++;
    }
    s.mappings = repos.mappings.countAll(t);
    long durationMs;
    foreach (m; repos.messages.findSince(t, since)) {
      s.messagesLast24h++;
      durationMs += m.durationMs;
      if (m.status == MessageStatus.completed)
        s.completedLast24h++;
      else
        s.failedLast24h++;
    }
    s.openFailures = repos.messages.findAll(t).count!(m => needsAttention(m.status));
    s.successRatePercent = s.messagesLast24h ? s.completedLast24h * 100 / s.messagesLast24h : 0;
    s.meanDurationMs = s.messagesLast24h ? durationMs / s.messagesLast24h : 0;
    foreach (a; repos.apiProxies.findAll(t)) {
      s.apiProxies++;
      if (a.status == ApiStatus.published)
        s.publishedApis++;
    }
    s.apiProducts = repos.apiProducts.countAll(t);
    foreach (q; repos.queues.findAll(t)) {
      s.queues++;
      s.queuedMessages += q.messageCount;
      if (q.isFull)
        s.fullQueues++;
    }
    s.subscriptions = repos.subscriptions.countAll(t);
    foreach (p; repos.partners.findAll(t)) {
      s.partners++;
      if (p.active)
        s.activePartners++;
    }
    foreach (w; repos.webhooks.findAll(t)) {
      s.webhooks++;
      if (w.isFailing)
        s.failingWebhooks++;
    }
    s.accounts = repos.accounts.countAll(t);
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        auto q = entry.quota;
        s.flowQuota = q.flows;
        s.messageQuota = q.messagesPerDay;
        s.apiProxyQuota = q.apiProxies;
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
  assert(statisticNames.length == 36 && statisticNames[0] == "packages");
}
