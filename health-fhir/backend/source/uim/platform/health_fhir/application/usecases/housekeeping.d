/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action): audit log entries
/// beyond logRetentionDays are purged. Clinical data is never removed.
module uim.platform.health_fhir.application.usecases.housekeeping;

import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : HealthFhirInteractor, IHousekeeping {
  this(HealthFhirRepositories repos, IClock clock, IAuditTrail audit, IHealthFhirUnitOfWork unitOfWork, HealthFhirPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() { r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays)); });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
