/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Results of the version, personalization, log and demo operations.
module uim.platform.ui_flexibility.application.dtos.results;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

/// A discarded draft (or a deleted version) with its content.
struct DiscardResult {
  string versionId;
  long changes;
  long variants;
}

/// Removed personalization of a user for an app.
struct ResetResult {
  string applicationId;
  string userId;
  long personalizations;
  long changes;
  long variants;
}

struct PurgeResult {
  long entries;
}

struct SeedResult {
  long applications;
  long changes;
  long variants;
  long versions;
  long personalizations;
}
