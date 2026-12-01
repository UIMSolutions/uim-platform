/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The print client protocol. A client authenticates with its token,
/// reports heartbeats, fetches the pending tasks of the dispatching queues
/// routed to its printers (by priority, then age), downloads their documents
/// and reports processing / printed / failed — or releases a task back to
/// its queue (pending). Heartbeats are audited only when the client's state
/// changes, so a polling client does not flood the audit log.
module uim.platform.print.application.usecases.client_protocol;

import uim.platform.print;

mixin(ShowModule!());

@safe:

class ClientProtocolUseCase : PrtInteractor, IPrintClientProtocol {
  protected IClientTokenService tokens;

  this(PrtRepositories repos, IClock clock, IAuditTrail audit, IPrtUnitOfWork unitOfWork, PrtPolicy policy,
    IClientTokenService tokens) {
    super(repos, clock, audit, unitOfWork, policy);
    this.tokens = tokens;
  }

  PrintClient authenticate(TenantId t, string token) {
    auto text = token.strip;
    auto dot = text.indexOf('.');
    if (dot > 0 && dot < text.length - 1 && isValidId(text[0 .. dot])) {
      auto c = repos.clients.findById(t, PrintClientId(text[0 .. dot]));
      if (!c.isNull && c.hasToken && tokens.verify(text[dot + 1 .. $], c.tokenHash))
        return c;
    }
    throw PrtException.unauthorized("auth.clientToken");
  }

  PrintClient heartbeat(TenantId t, PrintClient c, HeartbeatInput i) {
    void take(ref string target, string value, size_t max) {
      auto v = value.strip;
      if (v.length)
        target = v.length > max ? v[0 .. max] : v;
    }

    take(c.clientVersion, i.clientVersion, 50);
    take(c.osType, i.osType, 50);
    take(c.osVersion, i.osVersion, 50);
    if (i.hostName.strip.length && isValidHost(i.hostName.strip))
      c.hostName = i.hostName.strip;
    if (i.ipAddress.strip.length && isValidHost(i.ipAddress.strip))
      c.ipAddress = i.ipAddress.strip;
    auto to = i.status.strip.toLower == "error" ? PrintClientStatus.error : PrintClientStatus.active;
    auto from = c.status;
    c.status = to;
    c.lastSeenAt = now;
    repos.clients.save(c);
    if (from != to)
      emit(to == PrintClientStatus.error ? "agent.error" : "agent.connected", t, actorOf(c), c.id.value,
        Json(["message": Json(i.message.length > 500 ? i.message[0 .. 500] : i.message)]));
    return c;
  }

  ClientJob[] fetch(TenantId t, PrintClient c, size_t max) {
    auto limit = max == 0 || max > policy.maxFetchTasks ? policy.maxFetchTasks : max;
    Printer[string] printers;
    foreach (p; repos.printers.findByReference(t, "clientId", c.id.value))
      printers[p.id.value] = p;
    PrintQueue[string] queues;
    foreach (q; repos.queues.findAll(t))
      if (q.dispatches && q.printerId.value in printers)
        queues[q.id.value] = q;
    PrintTask[] pending;
    foreach (x; repos.tasks.findAll(t))
      if (x.status == PrintTaskStatus.pending && x.queueId.value in queues)
        pending ~= x;
    pending.sort!((a, b) => fetchOrder(a, b));
    if (pending.length > limit)
      pending = pending[0 .. limit];

    ClientJob[] jobs;
    batch(() {
      foreach (x; pending) {
        transition(x, PrintTaskStatus.fetched, now);
        x.clientId = c.id.value;
        stampUpdated(x, actorOf(c), now);
        repos.tasks.save(x);
        ClientJob job;
        job.task = x;
        job.queue = queues[x.queueId.value];
        job.printer = printers[job.queue.printerId.value];
        job.document = repos.documents.findById(t, x.documentId);
        job.document.content = ""; // downloaded separately
        jobs ~= job;
      }
      c.lastSeenAt = now;
      if (c.status != PrintClientStatus.error)
        c.status = PrintClientStatus.active;
      repos.clients.save(c);
    });
    if (jobs.length)
      emit("agent.fetched", t, actorOf(c), c.id.value, Json(["tasks": Json(jobs.length)]));
    return jobs;
  }

  PrintTask report(TenantId t, PrintClient c, PrintTaskId id, string status, string errorMessage) {
    auto x = required(repos.tasks.findById(t, id), "task", id.value);
    if (x.clientId != c.id.value)
      throw PrtException.ruleViolation("rule.taskNotOfClient", id.value);
    auto to = parseDomainEnum!PrintTaskStatus(status, "status");
    if (!reportableStatuses.canFind(to))
      throw PrtException.invalid("error.reportedStatus", status,
        reportableStatuses.map!(s => cast(string) s).join(", "));
    transition(x, to, now, errorMessage);
    stampUpdated(x, actorOf(c), now);
    repos.tasks.save(x);
    auto data = Json(["status": Json(cast(string) to), "client": Json(c.id.value)]);
    if (to == PrintTaskStatus.failed && x.errorMessage.length)
      data["message"] = x.errorMessage;
    emit(to == PrintTaskStatus.pending ? "task.released" : "task." ~ cast(string) to, t, actorOf(c), id.value, data);
    return x;
  }

  DocumentContent download(TenantId t, PrintClient c, PrintDocumentId id) {
    foreach (x; repos.tasks.findByReference(t, "documentId", id.value))
      if (x.isOpen && x.clientId == c.id.value)
        return contentOf(required(repos.documents.findById(t, id), "document", id.value));
    throw PrtException.notFound("document", id.value);
  }

  /// The actor of client events in the audit log.
  protected static UserId actorOf(const PrintClient c) {
    return UserId("client:" ~ c.id.value);
  }
}
