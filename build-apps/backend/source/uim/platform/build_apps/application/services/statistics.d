/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.build_apps.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

/// The numeric members of BuildAppsStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!BuildAppsStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class BuildAppsStatisticsService : IBuildAppsStatisticsService {
  protected BuildAppsRepositories repos;
  protected IClock clock;
  protected BuildAppsPolicy policy;

  this(BuildAppsRepositories repos, IClock clock, BuildAppsPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  BuildAppsStatistics compute(TenantId t) {
    BuildAppsStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (a; repos.applications.findAll(t)) {
      s.applications++;
      final switch (a.appType) {
      case AppType.web:
        s.webApplications++;
        break;
      case AppType.mobile:
        s.mobileApplications++;
        break;
      case AppType.webAndMobile:
        s.hybridApplications++;
        break;
      }
      if (a.isArchived) {
        s.archivedApplications++;
        continue; // archived applications need no attention
      }
      if (a.status == AppStatus.draft)
        s.draftApplications++;
      else if (a.status == AppStatus.published)
        s.publishedApplications++;
      if (a.buildState == BuildState.failed)
        s.failedApplications++;
      else if (a.buildState == BuildState.notBuilt)
        s.notBuiltApplications++;
    }
    s.pages = repos.pages.countAll(t);
    s.components = repos.components.countAll(t);
    s.entities = repos.entities.countAll(t);
    foreach (c; repos.connections.findAll(t)) {
      s.connections++;
      if (!c.isComplete)
        s.incompleteConnections++;
    }
    s.flows = repos.flows.countAll(t);
    s.members = repos.members.countAll(t);
    foreach (b; repos.builds.findAll(t)) {
      s.builds++;
      if (b.isDeployed)
        s.deployedBuilds++;
      if (b.startedAt < since)
        continue;
      s.buildsLast24h++;
      if (!b.succeeded)
        s.failedBuildsLast24h++;
    }
    s.successRatePercent = s.buildsLast24h ? (s.buildsLast24h - s.failedBuildsLast24h) * 100 / s.buildsLast24h : 0;
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        s.applicationQuota = entry.quota.applications;
        s.buildQuota = entry.quota.buildsPerDay;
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
      if (e.category == LogCategory.design || e.category == LogCategory.operation)
        s.changesLast24h++;
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.logWarningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames[0] == "applications" && statisticNames.canFind("buildQuota") && !statisticNames.canFind("tenantId"));
}
