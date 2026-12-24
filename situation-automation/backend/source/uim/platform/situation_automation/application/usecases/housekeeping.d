/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action): situations past
/// their target time are escalated; situations closed more than
/// situationRetentionDays ago and audit log entries beyond logRetentionDays
/// are purged.
module uim.platform.situation_automation.application.usecases.housekeeping;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// Status message of situations escalated by the housekeeping.
enum string overdueMessage = "Target time exceeded";

class HousekeepingUseCase : SituationAutomationInteractor, IHousekeeping {
  this(SituationAutomationRepositories repos, IClock clock, IAuditTrail audit, ISituationAutomationUnitOfWork unitOfWork, SituationAutomationPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    Situation[] escalated;
    batch(() {
      auto cutoff = plusDays(at, -policy.situationRetentionDays);
      foreach (s; repos.situations.findAll(t)) {
        if (s.isOverdue(at) && s.status != SituationStatus.escalated) {
          s.status = SituationStatus.escalated;
          s.statusMessage = overdueMessage;
          s.statusChangedAt = at;
          stampUpdated(s, actor, at);
          repos.situations.save(s);
          escalated ~= s;
        } else if (s.isClosed && s.resolvedAt > 0 && s.resolvedAt < cutoff && repos.situations.removeById(t, s.id))
          r.situations++;
      }
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    r.escalated = escalated.length;
    foreach (s; escalated)
      emit("situation.escalated", t, actor, s.id.value, Json(["name": Json(s.name),
        "situationTemplateId": Json(s.situationTemplateId.value), "reason": Json(overdueMessage)]));
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
