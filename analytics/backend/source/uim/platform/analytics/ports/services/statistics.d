/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.analytics.ports.services.statistics;

import uim.platform.analytics;

mixin(ShowModule!());

@safe:

struct AnalyticsStatistics {
  TenantId tenantId;
  long connections;
  long activeConnections;
  long failedConnections; /// status error
  long assets; /// visible to the caller of the KPIs: all of the tenant
  long draftAssets;
  long publishedAssets;
  long archivedAssets;
  long stories;
  long dashboards;
  long models;
  long planningViews;
  long datasets;
  long publicationsLast24h;
  long connectionQuota; /// 0 = unlimited
  long assetQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration entries of the audit log
  long logEntriesLast24h;
  long logWarningsLast24h;
}

interface IAnalyticsStatisticsService {
  AnalyticsStatistics compute(TenantId t);
}
