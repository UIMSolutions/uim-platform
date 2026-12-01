/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API, the CLI and the GUI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI, GUI) a trusted caller.
module uim.platform.print.presentation.odata.engine;

import uim.platform.print;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates PrintException.
class PortProvider : IEntitySetProvider {
  protected DelegateEntitySetProvider inner;

  this(DelegateEntitySetProvider inner) {
    this.inner = inner;
  }

  Json[] list(const RequestContext ctx) {
    return translated!(Json[])(() => inner.list(ctx));
  }

  Json get(const RequestContext ctx, string key) {
    return translated!Json(() => inner.get(ctx, key));
  }

  Json create(const RequestContext ctx, Json payload) {
    return translated!Json(() => inner.create(ctx, payload));
  }

  Json update(const RequestContext ctx, string key, Json payload) {
    return translated!Json(() => inner.update(ctx, key, payload));
  }

  void remove(const RequestContext ctx, string key) {
    translated!void(() { inner.remove(ctx, key); });
  }
}

/// The OData engine of uim.service with localized errors: the messages of
/// the generic checks (scopes, unknown properties, types) follow the
/// caller's language like the business messages.
class PrtODataEngine : ODataEngine {
  this(ODataServiceModel model) {
    super(model);
  }

  override ODataPage query(const RequestContext ctx, string setName, const ODataQuery q) {
    return translated!ODataPage(() => super.query(ctx, setName, q));
  }

  override Json read(const RequestContext ctx, string setName, string key) {
    return translated!Json(() => super.read(ctx, setName, key));
  }

  override Json create(const RequestContext ctx, string setName, Json payload) {
    return translated!Json(() => super.create(ctx, setName, payload));
  }

  override Json update(const RequestContext ctx, string setName, string key, Json payload) {
    return translated!Json(() => super.update(ctx, setName, key, payload));
  }

  override void remove(const RequestContext ctx, string setName, string key) {
    translated!void(() { super.remove(ctx, setName, key); });
  }

  override Json invoke(const RequestContext ctx, string actionName, Json parameters) {
    return translated!Json(() => super.invoke(ctx, actionName, parameters));
  }
}

ODataEngine printEngine(PrtPorts ports, IClock clock, size_t maxPageSize = 0, long clientTimeoutSeconds = 300) {
  auto engine = new PrtODataEngine(printModel());

  Caller caller(const RequestContext ctx) {
    return callerOf(ctx, engine.enforceScopes);
  }

  /// A provider over a maintained resource port; rows(t, entities) builds
  /// the rows of many entities at once (derived facts once per call).
  PortProvider resourceProvider(TEntity, TId, TInput, R)(IManageResource!(TEntity, TId, TInput) port, R rows) {
    auto p = new DelegateEntitySetProvider;
    p.onList = (const RequestContext ctx) => rows(tenantOf(ctx), port.list(tenantOf(ctx), caller(ctx)));
    p.onGet = (const RequestContext ctx, string key) => rows(tenantOf(ctx), [
      port.get(tenantOf(ctx), TId(key), caller(ctx))
    ])[0];
    p.onCreate = (const RequestContext ctx, Json payload) => rows(tenantOf(ctx), [
      port.create(createCommandOf!TInput(ctx, engine.enforceScopes, payload))
    ])[0];
    p.onUpdate = (const RequestContext ctx, string key, Json payload) => rows(tenantOf(ctx), [
      port.update(updateCommandOf!TInput(ctx, engine.enforceScopes, key, payload))
    ])[0];
    p.onRemove = (const RequestContext ctx, string key) { port.remove(tenantOf(ctx), TId(key), caller(ctx)); };
    return new PortProvider(p);
  }

  // ── lookups (the system view: facts, not visibility) ────────────────────
  auto system = Caller.system();

  TaskCounts[string] taskCountsBy(alias key)(TenantId t) {
    TaskCounts[string] n;
    foreach (x; ports.tasks.list(t, system)) {
      auto k = key(x);
      auto c = n.get(k, TaskCounts.init);
      c.total++;
      if (x.isOpen)
        c.open++;
      if (x.status == PrintTaskStatus.pending)
        c.pending++;
      n[k] = c;
    }
    return n;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] queueRows(TenantId t, PrintQueue[] items) {
    string[string] printers;
    foreach (p; ports.printers.list(t, system))
      printers[p.id.value] = p.name;
    auto counts = taskCountsBy!(x => x.queueId.value)(t);
    return items.map!(q => queueRow(q, printers.get(q.printerId.value, ""), counts.get(q.id.value, TaskCounts.init)))
      .array;
  }

  Json[] printerRows(TenantId t, Printer[] items) {
    string[string] clients;
    foreach (c; ports.clients.list(t, system))
      clients[c.id.value] = c.name;
    long[string] queues;
    foreach (q; ports.queues.list(t, system))
      if (!q.printerId.isNull)
        queues[q.printerId.value]++;
    return items.map!(p => printerRow(p, clients.get(p.clientId.value, ""), queues.get(p.id.value, 0))).array;
  }

  Json[] documentRows(TenantId t, PrintDocument[] items) {
    auto now = clock.now;
    auto counts = taskCountsBy!(x => x.documentId.value)(t);
    return items.map!(d => documentRow(d, counts.get(d.id.value, TaskCounts.init), now)).array;
  }

  Json[] clientRows(TenantId t, PrintClient[] items) {
    auto now = clock.now;
    long[string] printers;
    foreach (p; ports.printers.list(t, system))
      if (!p.clientId.isNull)
        printers[p.clientId.value]++;
    return items.map!(c => clientRow(c, printers.get(c.id.value, 0),
        c.status == PrintClientStatus.active && !c.isSilentAt(now, clientTimeoutSeconds))).array;
  }

  Json[] taskRows(TenantId t, PrintTask[] items) {
    string[string] printerNames;
    foreach (p; ports.printers.list(t, system))
      printerNames[p.id.value] = p.name;
    PrintQueue[string] queues;
    foreach (q; ports.queues.list(t, system))
      queues[q.id.value] = q;
    string[2][string] documents;
    foreach (d; ports.documents.list(t, system))
      documents[d.id.value] = [d.fileName, cast(string) d.format];
    return items.map!((x) {
      TaskFacts f;
      if (auto q = x.queueId.value in queues) {
        f.queueName = q.name;
        f.printerId = q.printerId.value;
        f.printerName = printerNames.get(q.printerId.value, "");
        f.maxRetries = q.maxRetries;
      }
      if (auto d = x.documentId.value in documents) {
        f.documentName = (*d)[0];
        f.format = (*d)[1];
      }
      return taskRow(x, f);
    }).array;
  }

  Json[] roleRows(TenantId t, Role[] items) {
    long[string] users;
    foreach (u; ports.users.listUsers(t))
      foreach (r; u.roles)
        users[r]++;
    return items.map!(r => roleRow(r, users.get(r.id.value, 0))).array;
  }

  Json userRowOf(TenantId t, UserAccount u) {
    return userRow(u, ports.users.scopesOf(t, u), clock.now);
  }

  // ── entity sets ─────────────────────────────────────────────────────────
  engine.provide("Queues", resourceProvider(
      cast(IManageResource!(PrintQueue, PrintQueueId, QueueInput)) ports.queues, &queueRows));
  engine.provide("Printers", resourceProvider(
      cast(IManageResource!(Printer, PrinterId, PrinterInput)) ports.printers, &printerRows));
  engine.provide("Documents", resourceProvider(
      cast(IManageResource!(PrintDocument, PrintDocumentId, DocumentInput)) ports.documents, &documentRows));
  engine.provide("Clients", resourceProvider(
      cast(IManageResource!(PrintClient, PrintClientId, ClientInput)) ports.clients, &clientRows));
  engine.provide("Tasks", resourceProvider(
      cast(IManageResource!(PrintTask, PrintTaskId, TaskInput)) ports.tasks, &taskRows));
  engine.provide("Roles", resourceProvider(cast(IManageResource!(Role, RoleId, RoleInput)) ports.roles, &roleRows));

  auto users = new DelegateEntitySetProvider;
  users.onList = (const RequestContext ctx) {
    auto t = tenantOf(ctx);
    return ports.users.listUsers(t).map!(u => userRowOf(t, u)).array;
  };
  users.onGet = (const RequestContext ctx, string key) => userRowOf(tenantOf(ctx), ports.users.getUser(tenantOf(ctx),
      UserAccountId(key)));
  users.onCreate = (const RequestContext ctx, Json p) => userRowOf(tenantOf(ctx), ports.users.createUser(
      createUserRequest(ctx, p)));
  users.onUpdate = (const RequestContext ctx, string key, Json p) => userRowOf(tenantOf(ctx),
    ports.users.updateUser(updateUserRequest(ctx, key, p)));
  users.onRemove = (const RequestContext ctx, string key) {
    ports.users.deleteUser(tenantOf(ctx), UserAccountId(key), actorOf(ctx));
  };
  engine.provide("Users", new PortProvider(users));

  auto logs = new DelegateEntitySetProvider;
  logs.onList = (const RequestContext ctx) => ports.auditLog.list(tenantOf(ctx)).map!(e => logEntryRow(e)).array;
  logs.onGet = (const RequestContext ctx, string key) => logEntryRow(ports.auditLog.get(tenantOf(ctx), LogEntryId(key)));
  engine.provide("LogEntries", new PortProvider(logs));

  auto statistics = new DelegateEntitySetProvider;
  statistics.keyProperty = "tenantId";
  statistics.onGet = (const RequestContext ctx, string key) => statisticsRow(ports.statistics.compute(tenantOf(ctx)));
  engine.provide("Statistics", new PortProvider(statistics));

  // ── actions ─────────────────────────────────────────────────────────────
  void action(string name, Json delegate(const RequestContext, Json) @safe handler) {
    engine.handle(name, (const RequestContext ctx, Json p) => translated!Json(() => handler(ctx, p)));
  }

  Json taskRowOf(const RequestContext ctx, PrintTask x) {
    return taskRows(tenantOf(ctx), [x])[0];
  }

  action("SubmitPrintJob", (ctx, p) => taskRowOf(ctx, ports.tasks.print(printJobCommandOf(ctx, engine.enforceScopes, p))));
  action("CancelTask", (ctx, p) => taskRowOf(ctx, ports.tasks.cancel(tenantOf(ctx), PrintTaskId(idParam(p)), caller(ctx))));
  action("RetryTask", (ctx, p) => taskRowOf(ctx, ports.tasks.retry(tenantOf(ctx), PrintTaskId(idParam(p)), caller(ctx))));
  action("SetTaskStatus", (ctx, p) => taskRowOf(ctx, ports.tasks.setStatus(tenantOf(ctx), PrintTaskId(idParam(p)),
      idParam(p, "status"), textOf(p, "errorMessage"), caller(ctx))));
  action("SetQueueStatus", (ctx, p) => queueRows(tenantOf(ctx), [
      ports.queues.setStatus(tenantOf(ctx), PrintQueueId(idParam(p)), idParam(p, "status"), caller(ctx))
    ])[0]);
  action("SetPrinterStatus", (ctx, p) => printerRows(tenantOf(ctx), [
      ports.printers.setStatus(tenantOf(ctx), PrinterId(idParam(p)), idParam(p, "status"), caller(ctx))
    ])[0]);
  action("IssueClientToken", (ctx, p) => resultRow(ports.clients.issueToken(tenantOf(ctx), PrintClientId(idParam(p)),
      caller(ctx))));
  action("RunHousekeeping", (ctx, p) => resultRow(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultRow(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultRow(seedDemoData(ports, tenantOf(ctx), actorOf(ctx))));

  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
