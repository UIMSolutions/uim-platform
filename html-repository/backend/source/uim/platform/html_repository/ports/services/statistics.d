/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.html_repository.ports.services.statistics;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

struct HtmlRepositoryStatistics {
  TenantId tenantId;
  long appHosts;
  long activeHosts;
  long suspendedHosts;
  long runtimeHosts; /// plan app-runtime
  long apps;
  long deployedApps;
  long draftApps;
  long undeployedApps;
  long publicApps;
  long versions;
  long draftVersions;
  long activeVersions;
  long deprecatedVersions;
  long archivedVersions;
  long files;
  long storedBytes;
  long servedBytes; /// size of the active versions
  long routes;
  long enabledRoutes;
  long brokenRoutes; /// enabled, but the application has no active version
  long deployments;
  long deploymentsLast24h;
  long failedDeploymentsLast24h;
  long cacheEntries;
  long cacheBytes;
  long cacheHits;
  long cacheMisses;
  long cacheHitPercent;
  long hostQuota; /// 0 = unlimited
  long appQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and operation entries of the audit log
  long logEntriesLast24h;
  long logWarningsLast24h;
}

interface IHtmlRepositoryStatisticsService {
  HtmlRepositoryStatistics compute(TenantId t);
}
