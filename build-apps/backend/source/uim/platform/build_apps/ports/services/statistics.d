/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.build_apps.ports.services.statistics;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

struct BuildAppsStatistics {
  TenantId tenantId;
  long applications;
  long webApplications;
  long mobileApplications;
  long hybridApplications; /// web and mobile
  long draftApplications;
  long publishedApplications;
  long archivedApplications;
  long failedApplications; /// last build failed
  long notBuiltApplications; /// never built or changed since
  long pages;
  long components;
  long entities;
  long connections;
  long incompleteConnections;
  long flows;
  long members;
  long builds;
  long deployedBuilds;
  long buildsLast24h;
  long failedBuildsLast24h;
  long successRatePercent; /// of the builds of the last 24 hours
  long applicationQuota; /// 0 = unlimited
  long buildQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// design and operation entries of the audit log
  long logEntriesLast24h;
  long logWarningsLast24h;
}

interface IBuildAppsStatisticsService {
  BuildAppsStatistics compute(TenantId t);
}
