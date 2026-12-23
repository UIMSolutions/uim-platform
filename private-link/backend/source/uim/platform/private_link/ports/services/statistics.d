/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.private_link.ports.services.statistics;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

struct PrivateLinkStatistics {
  TenantId tenantId;
  long instances;
  long azureInstances;
  long awsInstances;
  long gcpInstances;
  long readyInstances;
  long provisioningInstances;
  long pendingInstances;
  long failedInstances;
  long suspendedInstances;
  long endpoints;
  long readyEndpoints;
  long pendingEndpoints; /// awaiting acceptance
  long brokenEndpoints; /// rejected, failed or disconnected
  long bindings;
  long activeBindings;
  long revokedBindings;
  long bindingsLast24h;
  long availabilityPercent; /// ready instances of the not suspended ones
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

interface IPrivateLinkStatisticsService {
  PrivateLinkStatistics compute(TenantId t);
}
