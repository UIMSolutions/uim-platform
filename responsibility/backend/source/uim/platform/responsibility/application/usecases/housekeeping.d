/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action), all in one batch:
/// audit log and determination log retention, memberships expired longer
/// than the member retention, and active definitions past their validity
/// (→ inactive, so that the configuration shows what really applies).
module uim.platform.responsibility.application.usecases.housekeeping;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : RspInteractor, IHousekeeping {
  this(RspRepositories repos, IClock clock, IAuditTrail audit, IRspUnitOfWork unitOfWork, RspPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
      r.determinationLogs = repos.determinations.removeBefore(t, plusDays(at, -policy.determinationRetentionDays));
      auto memberCutoff = plusDays(at, -policy.memberRetentionDays);
      foreach (m; repos.members.findAll(t))
        if (m.isExpiredAt(memberCutoff) && repos.members.removeById(t, m.id)) {
          r.expiredMembers++;
          emit("member.expired", t, actor, m.id.value, Json(["team": Json(m.teamId.value), "user": Json(m.userId)]));
        }
      foreach (d; repos.definitions.findAll(t))
        if (d.status == DefinitionStatus.active && d.isExpiredAt(at)) {
          d.status = DefinitionStatus.inactive;
          stampUpdated(d, actor, at);
          repos.definitions.save(d);
          r.expiredDefinitions++;
          emit("definition.expired", t, actor, d.id.value, Json(["validTo": Json(isoTimeText(d.validTo))]));
        }
    });
    if (r.logEntries + r.determinationLogs + r.expiredMembers + r.expiredDefinitions > 0)
      emit("housekeeping.done", t, actor, t.value, Json([
          "logEntries": Json(r.logEntries), "determinationLogs": Json(r.determinationLogs),
          "expiredMembers": Json(r.expiredMembers), "expiredDefinitions": Json(r.expiredDefinitions)
        ]));
    return r;
  }
}
