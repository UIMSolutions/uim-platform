/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.analytics.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.analytics;

mixin(ShowModule!());

@safe:

/// The numeric members of AnalyticsStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!AnalyticsStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class AnalyticsStatisticsService : IAnalyticsStatisticsService {
  protected AnalyticsRepositories repos;
  protected IClock clock;
  protected AnalyticsPolicy policy;

  this(AnalyticsRepositories repos, IClock clock, AnalyticsPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  AnalyticsStatistics compute(TenantId t) {
    AnalyticsStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (c; repos.connections.findAll(t)) {
      s.connections++;
      if (c.status == ConnectionStatus.active)
        s.activeConnections++;
      else if (c.status == ConnectionStatus.error)
        s.failedConnections++;
    }
    foreach (a; repos.assets.findAll(t)) {
      s.assets++;
      final switch (a.status) {
      case AssetStatus.draft:
        s.draftAssets++;
        break;
      case AssetStatus.published:
        s.publishedAssets++;
        break;
      case AssetStatus.archived:
        s.archivedAssets++;
        break;
      }
      final switch (a.kind) {
      case AssetKind.story:
        s.stories++;
        break;
      case AssetKind.dashboard:
        s.dashboards++;
        break;
      case AssetKind.model:
        s.models++;
        break;
      case AssetKind.planning:
        s.planningViews++;
        break;
      case AssetKind.dataset:
        s.datasets++;
        break;
      }
    }
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        s.connectionQuota = entry.quota.connections;
        s.assetQuota = entry.quota.assets;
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
    foreach (e; repos.logs.findSince(t, since)) {
      if (e.category == LogCategory.configuration || e.category == LogCategory.content)
        s.changesLast24h++;
      if (e.eventType == "asset.published")
        s.publicationsLast24h++;
    }
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.logWarningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 23 && statisticNames[0] == "connections");
}
