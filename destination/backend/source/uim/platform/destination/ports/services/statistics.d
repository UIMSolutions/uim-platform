/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.destination.ports.services.statistics;

import uim.platform.destination;

mixin(ShowModule!());

@safe:

struct DstStatistics {
  TenantId tenantId;
  long destinations;
  long activeDestinations;
  long inactiveDestinations;
  long httpDestinations;
  long onPremiseDestinations;
  long oauthDestinations;
  long instanceDestinations; /// level serviceInstance
  long checkedDestinations;
  long failedChecks;
  long fragments;
  long certificates;
  long keystores;
  long truststores;
  long expiringCertificates;
  long expiredCertificates;
  long lookups; /// sum of the lookup counters
  long lookupsLast24h; /// destinations looked up in the last 24 hours
  long destinationQuota; /// 0 = unlimited
  long certificateQuota;
  long fragmentQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and operation entries of the audit log
  long logEntriesLast24h;
  long warningsLast24h;
}

interface IDstStatisticsService {
  DstStatistics compute(TenantId t);
}
