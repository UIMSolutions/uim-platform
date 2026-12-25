/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.postgres.ports.services.statistics;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

struct PostgresStatistics {
  TenantId tenantId;
  long instances;
  long activeInstances;
  long provisioningInstances; /// ordered or being updated
  long stoppedInstances;
  long failedInstances;
  long memoryGb; /// of the active instances
  long storageGb; /// of all instances
  long unprotectedInstances; /// active, without an enabled backup policy
  long plans;
  long bindings; /// without the expired and revoked ones
  long activeBindings;
  long expiringBindings; /// within the next days
  long configurations;
  long backupPolicies;
  long failedBackups;
  long overdueBackups;
  long databaseUsers;
  long lockedDatabaseUsers;
  long extensions;
  long failedExtensions;
  long maintenanceWindows;
  long upcomingMaintenance; /// within a day
  long instanceQuota; /// 0 = unlimited
  long bindingQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and operation entries of the audit log
  long logEntriesLast24h;
  long logWarningsLast24h;
}

interface IPostgresStatisticsService {
  PostgresStatistics compute(TenantId t);
}
