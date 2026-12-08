/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.feature_flags.ports.services.statistics;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

struct FflStatistics {
  TenantId tenantId;
  long instances;
  long productionInstances;
  long flags;
  long enabledFlags;
  long disabledFlags;
  long archivedFlags;
  long temporaryFlags;
  long expiredFlags; /// temporary, past their expiry, not archived
  long unusedFlags; /// enabled, never evaluated
  long rules;
  long evaluations; /// written and pending
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and operation entries of the audit log
  long logEntriesLast24h;
  long warningsLast24h;
}

interface IFflStatisticsService {
  FflStatistics compute(TenantId t);
}
