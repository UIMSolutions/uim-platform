/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action): messages whose time
/// to live is over expire, messages not acknowledged in time return to their
/// queue, finished messages beyond messageRetentionDays and audit log
/// entries beyond logRetentionDays are purged.
module uim.platform.event_mesh.application.usecases.housekeeping;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : EventMeshInteractor, IHousekeeping {
  protected IMessaging messages;

  this(EventMeshRepositories repos, IClock clock, IAuditTrail audit, IEventMeshUnitOfWork unitOfWork, EventMeshPolicy policy,
    IMessaging messages) {
    super(repos, clock, audit, unitOfWork, policy);
    this.messages = messages;
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      auto upkeep = messages.upkeep(t);
      r.expired = upkeep.expired;
      r.redelivered = upkeep.redelivered;
      r.deadLettered = upkeep.deadLettered;
      r.messages = repos.messages.removeFinishedBefore(t, plusDays(at, -policy.messageRetentionDays));
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
