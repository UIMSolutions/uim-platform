/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.snowflake.ports.services.statistics;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

struct SnowflakeStatistics {
  TenantId tenantId;
  long accounts;
  long activeAccounts;
  long pendingAccounts; /// pending or processing
  long suspendedAccounts; /// suspended or inactive
  long failedAccounts;
  long connectors;
  long activeConnectors;
  long connectorErrors;
  long warehouses;
  long runningWarehouses;
  long creditsPerHour; /// of the running warehouses
  long alwaysOnWarehouses; /// running without auto suspend
  long databases; /// without the dropped ones
  long droppedDatabases;
  long shares;
  long activeShares;
  long shareErrors;
  long staleShares; /// active, not synchronized for a day
  long sharedTables; /// tables of the active shares
  long snowflakeRoles;
  long requests;
  long openRequests; /// pending or processing
  long failedRequests;
  long completedLast24h; /// requests completed
  long accountQuota; /// 0 = unlimited
  long warehouseQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and operation entries of the audit log
  long logEntriesLast24h;
  long logWarningsLast24h;
}

interface ISnowflakeStatisticsService {
  SnowflakeStatistics compute(TenantId t);
}
