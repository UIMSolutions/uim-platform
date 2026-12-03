/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.responsibility.ports.services.statistics;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct RspStatistics {
  TenantId tenantId;
  long categories;
  long teamTypes;
  long teams;
  long activeTeams;
  long members;
  long validMembers; /// valid today
  long functions;
  long contexts;
  long activeContexts;
  long rules;
  long activeRules;
  long definitions;
  long activeDefinitions; /// active and valid today
  long determinationsLast24h;
  long failedDeterminationsLast24h; /// no agent found or error
  long users;
  long lockedUsers;
  long roles;
  long logEntriesLast24h;
  long warningsLast24h;
}

interface IRspStatisticsService {
  RspStatistics compute(TenantId t);
}
