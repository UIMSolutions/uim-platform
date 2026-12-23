/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.datasphere_composer.ports.services.statistics;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

struct ComposerStatistics {
  TenantId tenantId;
  long providers;
  long activeProviders;
  long dataProducts;
  long enabledDataProducts;
  long rules;
  long activeRules;
  long configs;
  long mappings;
  long sourceRecords;
  long profiles;
  long mergedProfiles; /// profiles of more than one record
  long mergeRatePercent; /// of the last successful run
  long runs;
  long runsLast24h;
  long failedRunsLast24h;
  long successRatePercent; /// of the runs of the last 24 hours
  long findings; /// errors and warnings of the current check
  long productQuota; /// 0 = unlimited
  long runQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and operation entries of the audit log
  long logEntriesLast24h;
  long logWarningsLast24h;
}

interface IComposerStatisticsService {
  ComposerStatistics compute(TenantId t);
}
