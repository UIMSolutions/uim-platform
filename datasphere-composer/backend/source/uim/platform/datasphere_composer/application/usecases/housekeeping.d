/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action): old composition
/// runs beyond runRetentionDays (not the last successful one) and audit log entries beyond logRetentionDays
/// are purged.
module uim.platform.datasphere_composer.application.usecases.housekeeping;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : ComposerInteractor, IHousekeeping {
  this(ComposerRepositories repos, IClock clock, IAuditTrail audit, IComposerUnitOfWork unitOfWork, ComposerPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      auto cutoff = plusDays(at, -policy.runRetentionDays);
      string lastSuccessful;
      long lastStart = long.min;
      foreach (run; repos.runs.findAll(t))
        if (run.succeeded && run.startedAt >= lastStart) {
          lastSuccessful = run.id.value;
          lastStart = run.startedAt;
        }
      foreach (run; repos.runs.findAll(t))
        if (run.startedAt < cutoff && run.id.value != lastSuccessful && repos.runs.removeById(t, run.id))
          r.runs++;
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
