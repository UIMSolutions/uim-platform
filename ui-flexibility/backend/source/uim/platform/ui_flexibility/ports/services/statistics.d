/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.ui_flexibility.ports.services.statistics;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

struct FlxStatistics {
  TenantId tenantId;
  long applications;
  long activeApplications;
  long changes;
  long deliveredChanges;
  long customerChanges;
  long userChanges;
  long draftChanges;
  long variants;
  long publicVariants;
  long versions;
  long drafts;
  long personalizations;
  long personalizedUsers;
  long users;
  long lockedUsers;
  long roles;
  long logEntriesLast24h;
  long warningsLast24h;
}

interface IFlxStatisticsService {
  FlxStatistics compute(TenantId t);
}
