/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Periodic work of a tenant: ends the bindings past their expiry, removes the
/// bindings ended more than bindingRetentionDays ago and the audit log entries
/// beyond logRetentionDays, and moves missed maintenance windows to the next week.
module uim.platform.postgres.application.usecases.housekeeping;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : PostgresInteractor, IHousekeeping {
  this(PostgresRepositories repos, IClock clock, IAuditTrail audit, IPostgresUnitOfWork unitOfWork, PostgresPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) @trusted {
    HousekeepingResult r;
    auto at = now;
    auto cutoff = plusDays(at, -policy.bindingRetentionDays);
    ServiceBinding[] expired;
    batch(() {
      foreach (b; repos.bindings.findAll(t)) {
        if (b.isActive && b.isExpired(at)) {
          b.status = BindingStatus.expired;
          stampUpdated(b, actor, at);
          repos.bindings.save(b);
          expired ~= b;
        } else if (b.status.isEnded && b.updatedAt.toStdTime < cutoff && repos.bindings.removeById(t, b.id))
          r.removedBindings++;
      }
      foreach (m; repos.maintenanceWindows.findAll(t))
        if ((m.status == MaintenanceStatus.scheduled || m.status == MaintenanceStatus.completed) && m.nextMaintenanceAt > 0
          && plusSeconds(m.nextMaintenanceAt, m.durationHours * 3600L) <= at) {
          m.nextMaintenanceAt = nextWeekly(at, m.dayOfWeek, m.startHourUtc);
          stampUpdated(m, actor, at);
          repos.maintenanceWindows.save(m);
          r.movedWindows++;
        }
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    r.expiredBindings = expired.length;
    foreach (b; expired)
      emit("binding.expired", t, actor, b.id.value, Json([
          "name": Json(b.name), "instanceId": Json(b.instanceId.value)
        ]));
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }
}
