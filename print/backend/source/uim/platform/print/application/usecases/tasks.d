/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Print tasks. Submitting (Print) checks the queue (not inactive; "" = the
/// default queue), the document (exists, not expired) and the capabilities of
/// the queue's printer (format, color, duplex). Only pending tasks can be
/// changed. Owners cancel and retry their own tasks with Print; everything
/// else needs Operate. The status follows domain.services.lifecycle.
module uim.platform.print.application.usecases.tasks;

import uim.platform.print;

mixin(ShowModule!());

@safe:

class ManageTasksUseCase : ResourceInteractor!(PrintTask, PrintTaskId, TaskInput), IManageTasks {
  protected IManageDocuments documents;

  this(PrtRepositories repos, IClock clock, IAuditTrail audit, IPrtUnitOfWork unitOfWork, PrtPolicy policy,
    IManageDocuments documents) {
    super(repos, clock, audit, unitOfWork, policy);
    this.documents = documents;
  }

  protected override IPrtRepository!(PrintTask, PrintTaskId) store() {
    return repos.tasks;
  }

  protected override string term() {
    return "task";
  }

  protected override string eventPrefix() {
    return "task";
  }

  protected override string[] immutableAttributes() {
    return ["queueId", "documentId"];
  }

  protected override TaskInput toInput(const PrintTask e) {
    return TaskInput(e.jobName, e.queueId.value, e.documentId.value, e.senderApplication, e.copies, e.paperFormat,
      e.colorPrint, e.duplexPrint, e.tray, e.priority);
  }

  protected override void fromInput(TenantId t, ref PrintTask e, TaskInput i, bool creating, const Caller caller) {
    auto queueId = i.queueId.strip;
    if (queueId.length == 0) {
      auto fallback = defaultQueueOf(t);
      if (fallback.isNull)
        throw PrtException.ruleViolation("rule.noDefaultQueue");
      queueId = fallback.id.value;
    }
    auto q = queueOf(t, queueId);
    auto doc = documentOf(t, i.documentId);
    if (creating) {
      if (!q.acceptsTasks)
        throw PrtException.ruleViolation("rule.queueInactive", q.id.value);
      if (doc.isExpiredAt(now))
        throw PrtException.ruleViolation("rule.documentExpired", doc.id.value);
    }
    e.queueId = q.id;
    e.documentId = doc.id;
    e.jobName = i.jobName.strip.length ? i.jobName.strip : doc.fileName;
    e.senderApplication = i.senderApplication.strip;
    e.copies = i.copies;
    e.paperFormat = i.paperFormat.strip.length ? i.paperFormat.strip : q.paperFormat;
    e.colorPrint = i.colorPrint;
    e.duplexPrint = i.duplexPrint;
    e.tray = i.tray.strip;
    e.priority = i.priority;
    if (!q.printerId.isNull) {
      auto p = repos.printers.findById(t, q.printerId);
      if (!p.isNull) {
        if (e.colorPrint && !p.colorCapable)
          throw PrtException.ruleViolation("rule.colorUnsupported", p.id.value);
        if (e.duplexPrint && !p.duplexCapable)
          throw PrtException.ruleViolation("rule.duplexUnsupported", p.id.value);
        if (!p.supportsFormat(doc.format))
          throw PrtException.ruleViolation("rule.formatUnsupported", p.id.value, cast(string) doc.format);
      }
    }
  }

  protected override void authorizeWrite(TenantId t, const PrintTask e, const Caller caller) {
    caller.requireOwnerOr(e.createdBy, printScope, operateScope);
  }

  protected override void beforeSave(TenantId t, ref PrintTask e, bool creating, const string[] changed, const Caller caller) {
    if (!creating && e.status != PrintTaskStatus.pending)
      throw PrtException.ruleViolation("rule.taskNotEditable", e.id.value, cast(string) e.status);
  }

  protected override Json beforeRemove(TenantId t, const PrintTask e, const Caller caller) {
    if (e.status == PrintTaskStatus.fetched || e.status == PrintTaskStatus.processing)
      throw PrtException.ruleViolation("rule.taskNotEditable", e.id.value, cast(string) e.status);
    return Json(["status": Json(cast(string) e.status)]);
  }

  PrintTask print(PrintJobCommand c) {
    auto doc = documents.create(createCommand(c.tenantId, c.caller, "", c.document));
    try {
      CreateCommand!TaskInput task;
      task.tenantId = c.tenantId;
      task.caller = c.caller;
      task.input = c.task;
      task.input.values.documentId = doc.id.value;
      task.input.set("documentId");
      return create(task);
    } catch (Exception e) {
      repos.documents.removeById(c.tenantId, doc.id); // nothing to print: no orphan document
      throw e;
    }
  }

  PrintTask cancel(TenantId t, PrintTaskId id, const Caller caller) {
    auto e = get(t, id, caller);
    caller.requireOwnerOr(e.createdBy, printScope, operateScope);
    return move(t, e, PrintTaskStatus.cancelled, "", caller.user);
  }

  PrintTask retry(TenantId t, PrintTaskId id, const Caller caller) {
    auto e = get(t, id, caller);
    caller.requireOwnerOr(e.createdBy, printScope, operateScope);
    if (e.status != PrintTaskStatus.failed)
      throw PrtException.ruleViolation("rule.transition", cast(string) e.status, cast(string) PrintTaskStatus.pending);
    return move(t, e, PrintTaskStatus.pending, "", caller.user);
  }

  PrintTask setStatus(TenantId t, PrintTaskId id, string status, string errorMessage, const Caller caller) {
    caller.require(operateScope);
    auto e = get(t, id, caller);
    return move(t, e, parseDomainEnum!PrintTaskStatus(status, "status"), errorMessage, caller.user);
  }

  /// Apply a transition (retries are limited by the queue), save and audit.
  protected PrintTask move(TenantId t, PrintTask e, PrintTaskStatus to, string errorMessage, UserId actor) {
    auto q = repos.queues.findById(t, e.queueId);
    auto retried = e.status == PrintTaskStatus.failed && to == PrintTaskStatus.pending;
    transition(e, to, now, errorMessage, q.isNull ? 0 : q.maxRetries);
    stampUpdated(e, actor, now);
    repos.tasks.save(e);
    auto data = Json(["status": Json(cast(string) to)]);
    if (to == PrintTaskStatus.failed && e.errorMessage.length)
      data["message"] = e.errorMessage;
    emit(retried ? "task.retried" : "task." ~ cast(string) to, t, actor, e.id.value, data);
    return e;
  }
}
