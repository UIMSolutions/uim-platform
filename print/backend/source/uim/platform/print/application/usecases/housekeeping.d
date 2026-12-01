/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action): audit log
/// retention, finished tasks beyond the retentionDays of their queue,
/// expired documents no open task needs, and print clients that stopped
/// sending heartbeats (→ inactive). All in one batch.
module uim.platform.print.application.usecases.housekeeping;

import uim.platform.print;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : PrtInteractor, IHousekeeping {
  this(PrtRepositories repos, IClock clock, IAuditTrail audit, IPrtUnitOfWork unitOfWork, PrtPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));

      int[string] retention;
      foreach (q; repos.queues.findAll(t))
        retention[q.id.value] = q.retentionDays;
      foreach (x; repos.tasks.findAll(t))
        if (!x.isOpen && x.finishedAt > 0 && plusDays(x.finishedAt, retention.get(x.queueId.value, 7)) < at
          && repos.tasks.removeById(t, x.id))
          r.tasks++;

      bool[string] needed;
      foreach (x; repos.tasks.findAll(t))
        if (x.isOpen)
          needed[x.documentId.value] = true;
      foreach (d; repos.documents.findAll(t))
        if (d.isExpiredAt(at) && d.id.value !in needed && repos.documents.removeById(t, d.id))
          r.documents++;

      foreach (c; repos.clients.findAll(t))
        if (c.status == PrintClientStatus.active && c.isSilentAt(at, policy.clientTimeoutSeconds)) {
          c.status = PrintClientStatus.inactive;
          repos.clients.save(c);
          r.clients++;
          emit("agent.silent", t, actor, c.id.value);
        }
    });
    if (r.logEntries + r.tasks + r.documents + r.clients > 0)
      emit("housekeeping.done", t, actor, t.value, Json([
          "logEntries": Json(r.logEntries), "tasks": Json(r.tasks), "documents": Json(r.documents),
          "clients": Json(r.clients)
        ]));
    return r;
  }
}
