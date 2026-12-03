/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the housekeeping, purge and demo operations.
module uim.platform.responsibility.application.dtos.results;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct PurgeResult {
  long entries;
}

struct HousekeepingResult {
  long logEntries; /// audit log entries beyond the retention
  long determinationLogs; /// determination log entries beyond the retention
  long expiredMembers; /// memberships expired longer than the member retention
  long expiredDefinitions; /// definitions past their validity, set inactive
}

struct SeedResult {
  long categories;
  long teamTypes;
  long teams;
  long members;
  long functions;
  long contexts;
  long rules;
  long definitions;
  long determinations;
}
