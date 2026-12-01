/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Print queues (Manage; pausing and resuming: Operate). The first queue of a
/// tenant becomes its default; making a queue the default clears the flag of
/// the others. A queue with open tasks cannot be deleted; its finished tasks
/// are deleted with it.
module uim.platform.print.application.usecases.queues;

import uim.platform.print;

mixin(ShowModule!());

@safe:

class ManageQueuesUseCase : ResourceInteractor!(PrintQueue, PrintQueueId, QueueInput), IManageQueues {
  this(PrtRepositories repos, IClock clock, IAuditTrail audit, IPrtUnitOfWork unitOfWork, PrtPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPrtRepository!(PrintQueue, PrintQueueId) store() {
    return repos.queues;
  }

  protected override string term() {
    return "queue";
  }

  protected override string eventPrefix() {
    return "queue";
  }

  protected override QueueInput toInput(const PrintQueue e) {
    return QueueInput(e.name, e.description, cast(string) e.status, e.printerId.value, e.location, e.costCenter,
      e.paperFormat, e.isDefault, e.maxRetries, e.retentionDays);
  }

  protected override void fromInput(TenantId t, ref PrintQueue e, QueueInput i, bool creating, const Caller caller) {
    e.name = i.name.strip;
    e.description = i.description.strip;
    e.status = parseDomainEnumOr!PrintQueueStatus(i.status, PrintQueueStatus.active, "status");
    auto printer = i.printerId.strip;
    if (printer.length)
      printerOf(t, printer);
    e.printerId = PrinterId(printer);
    e.location = i.location.strip;
    e.costCenter = i.costCenter.strip;
    e.paperFormat = i.paperFormat.strip.length ? i.paperFormat.strip : "A4";
    e.isDefault = i.isDefault;
    e.maxRetries = i.maxRetries;
    e.retentionDays = i.retentionDays;
  }

  protected override void authorizeWrite(TenantId t, const PrintQueue e, const Caller caller) {
    caller.require(manageScope);
  }

  protected override void beforeSave(TenantId t, ref PrintQueue e, bool creating, const string[] changed,
    const Caller caller) {
    if (creating && defaultQueueOf(t).isNull)
      e.isDefault = true;
    if (!e.isDefault)
      return;
    auto id = e.id;
    batch(() {
      foreach (other; repos.queues.findAll(t))
        if (other.isDefault && other.id != id) {
          other.isDefault = false;
          stampUpdated(other, caller.user, now);
          repos.queues.save(other);
        }
    });
  }

  protected override Json beforeRemove(TenantId t, const PrintQueue e, const Caller caller) {
    auto open = openTasks(t, "queueId", e.id.value);
    if (open > 0)
      throw PrtException.ruleViolation("rule.queueHasOpenTasks", e.id.value, open.to!string);
    return Json(["tasks": Json(repos.tasks.removeByReference(t, "queueId", e.id.value))]);
  }

  PrintQueue setStatus(TenantId t, PrintQueueId id, string status, const Caller caller) {
    caller.require(operateScope);
    auto e = get(t, id, caller);
    auto to = parseDomainEnum!PrintQueueStatus(status, "status");
    if (e.status == to)
      return e;
    e.status = to;
    stampUpdated(e, caller.user, now);
    repos.queues.save(e);
    auto event = to == PrintQueueStatus.paused ? "queue.paused" : to == PrintQueueStatus.active ? "queue.resumed"
      : "queue.deactivated";
    emit(event, t, caller.user, id.value);
    return e;
  }

  PrintQueue defaultQueue(TenantId t) {
    return defaultQueueOf(t);
  }
}
