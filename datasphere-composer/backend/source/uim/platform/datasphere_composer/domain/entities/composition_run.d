/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// One execution of the composition: the check, the counts of the pipeline
/// (records in, mapped, failed; profiles created and merged), its findings
/// and log. A failed run leaves the profiles unchanged.
module uim.platform.datasphere_composer.domain.entities.composition_run;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

struct CompositionRun {
  mixin TenantEntity!CompositionRunId;

  string name;
  string description;
  RunStatus status = RunStatus.completed;
  long startedAt;
  long finishedAt;
  long durationMicros;
  string[] dataProductIds; /// included data products
  string[] ruleIds; /// applied rules
  int totalInputRecords;
  int processedRecords; /// mapped records with an identifier
  int failedRecords; /// unreadable or without an identifier
  int createdProfiles;
  int mergedProfiles; /// profiles of more than one record
  int matches; /// merges made by the rules
  int preventedMerges; /// merges refused by preventMerge or unique rules
  int errors;
  int warnings;
  Finding[] findings;
  string[] runLog;

  bool succeeded() const {
    return status == RunStatus.completed;
  }

  /// Share of the processed records merged away, in percent.
  int mergeRatePercent() const {
    return processedRecords ? (processedRecords - createdProfiles) * 100 / processedRecords : 0;
  }
}

///
unittest {
  CompositionRun r;
  r.processedRecords = 10;
  r.createdProfiles = 7;
  assert(r.mergeRatePercent == 30 && r.succeeded);
}
