/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.html_repository.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// The numeric members of HtmlRepositoryStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!HtmlRepositoryStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class HtmlRepositoryStatisticsService : IHtmlRepositoryStatisticsService {
  protected HtmlRepositoryRepositories repos;
  protected IClock clock;
  protected HtmlRepositoryPolicy policy;
  protected IContentCache cache;

  this(HtmlRepositoryRepositories repos, IClock clock, HtmlRepositoryPolicy policy, IContentCache cache = null) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
    this.cache = cache !is null ? cache : new NullContentCache;
  }

  HtmlRepositoryStatistics compute(TenantId t) {
    HtmlRepositoryStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (h; repos.hosts.findAll(t)) {
      s.appHosts++;
      if (h.isActive)
        s.activeHosts++;
      else
        s.suspendedHosts++;
      if (!h.ownsApps)
        s.runtimeHosts++;
    }
    bool[string] deployed;
    foreach (a; repos.apps.findAll(t)) {
      s.apps++;
      final switch (a.status) {
      case AppStatus.deployed:
        s.deployedApps++;
        deployed[a.id.value] = true;
        break;
      case AppStatus.draft:
        s.draftApps++;
        break;
      case AppStatus.undeployed:
        s.undeployedApps++;
        break;
      }
      if (a.isPublic)
        s.publicApps++;
    }
    foreach (v; repos.versions.findAll(t)) {
      s.versions++;
      final switch (v.status) {
      case VersionStatus.draft:
        s.draftVersions++;
        break;
      case VersionStatus.active:
        s.activeVersions++;
        s.servedBytes += v.totalBytes;
        break;
      case VersionStatus.deprecated_:
        s.deprecatedVersions++;
        break;
      case VersionStatus.archived:
        s.archivedVersions++;
        break;
      }
    }
    s.files = repos.files.countAll(t);
    s.storedBytes = repos.files.totalBytes(t);
    foreach (r; repos.routes.findAll(t)) {
      s.routes++;
      if (r.enabled) {
        s.enabledRoutes++;
        if (r.appId.value !in deployed)
          s.brokenRoutes++;
      }
    }
    foreach (d; repos.deployments.findAll(t)) {
      s.deployments++;
      if (d.createdAt.toStdTime >= since) {
        s.deploymentsLast24h++;
        if (!d.succeeded)
          s.failedDeploymentsLast24h++;
      }
    }
    auto c = cache.stats(t);
    s.cacheEntries = c.entries;
    s.cacheBytes = c.bytes;
    s.cacheHits = c.hits;
    s.cacheMisses = c.misses;
    s.cacheHitPercent = c.hitPercent;
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        s.hostQuota = entry.quota.appHosts;
        s.appQuota = entry.quota.apps;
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
  assert(statisticNames[0] == "appHosts" && statisticNames.canFind("cacheHitPercent") && !statisticNames.canFind("tenantId"));
}
