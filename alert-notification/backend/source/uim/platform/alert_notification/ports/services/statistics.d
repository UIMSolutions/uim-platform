/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.alert_notification.ports.services.statistics;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

struct AnsStatistics {
  TenantId tenantId;
  long plans;
  long availablePlans;
  long instances; /// not deleted
  long activeInstances;
  long pendingInstances; /// provisioning, updating or deleting
  long stoppedInstances;
  long failedInstances;
  long provisionedMemoryMb; /// memory of the instances that are not deleted
  long bindings;
  long activeBindings; /// active and not expired
  long expiringBindings; /// active, expiring within 7 days
  long accessRules;
  long cacheEntries; /// keys that are not expired
  long usedMemoryKb;
  long hitRatePercent; /// over all instances
  long evictedKeys;
  long expiredKeys;
  long backups;
  long completedBackups;
  long failedBackups;
  long users;
  long lockedUsers;
  long roles;
  long logEntriesLast24h;
  long warningsLast24h;
}

interface IAnsStatisticsService {
  AnsStatistics compute(TenantId t);
}
