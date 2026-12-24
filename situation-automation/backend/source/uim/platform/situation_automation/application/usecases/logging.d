/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The audit log: newest first, read only; entries older than the retention
/// (logRetentionDays) are purged on demand and by the housekeeping worker.
module uim.platform.situation_automation.application.usecases.logging;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

class AuditLogUseCase : SituationAutomationInteractor, IAuditLog {
  this(SituationAutomationRepositories repos, IClock clock, IAuditTrail audit, ISituationAutomationUnitOfWork unitOfWork, SituationAutomationPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  LogEntry[] list(TenantId t) {
    auto entries = repos.logs.findAll(t);
    entries.reverse();
    return entries;
  }

  LogEntry get(TenantId t, LogEntryId id) {
    return required(repos.logs.findById(t, id), "logEntry", id.value);
  }

  PurgeResult purge(TenantId t, UserId actor) {
    PurgeResult r;
    batch(() { r.entries = repos.logs.removeBefore(t, plusDays(now, -policy.logRetentionDays)); });
    if (r.entries > 0)
      emit("log.purged", t, actor, t.value, Json([
          "entries": Json(r.entries), "retentionDays": Json(policy.logRetentionDays)
        ]));
    return r;
  }
}
