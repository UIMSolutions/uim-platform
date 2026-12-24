/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API and the CLI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI) a trusted caller.
module uim.platform.solution_lifecycle.presentation.odata.engine;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates SolutionLifecycleException.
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
class SolutionLifecycleODataEngine : ODataEngine {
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

ODataEngine solutionLifecycleEngine(SolutionLifecyclePorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new SolutionLifecycleODataEngine(solutionLifecycleModel());
  Caller caller(const RequestContext ctx) {
    return callerOf(ctx, engine.enforceScopes);
  }

  /// A provider over a maintained resource port; rows(ctx, entities) builds
  /// the rows of many entities at once (derived facts once per call).
  PortProvider resourceProvider(TEntity, TId, TInput, R)(IManageResource!(TEntity, TId, TInput) port, R rows) {
    auto p = new DelegateEntitySetProvider;
    p.onList = (const RequestContext ctx) => rows(ctx, port.list(tenantOf(ctx), caller(ctx)));
    p.onGet = (const RequestContext ctx, string key) => rows(ctx, [
      port.get(tenantOf(ctx), TId(key), caller(ctx))
    ])[0];
    p.onCreate = (const RequestContext ctx, Json payload) => rows(ctx, [
      port.create(createCommandOf!TInput(ctx, engine.enforceScopes, payload))
    ])[0];
    p.onUpdate = (const RequestContext ctx, string key, Json payload) => rows(ctx, [
      port.update(updateCommandOf!TInput(ctx, engine.enforceScopes, key, payload))
    ])[0];
    p.onRemove = (const RequestContext ctx, string key) { port.remove(tenantOf(ctx), TId(key), caller(ctx)); };
    return new PortProvider(p);
  }

  // ── lookups (the system view: facts, not visibility) ────────────────────
  auto system = Caller.system();

  // ── row builders with derived facts ─────────────────────────────────────

  Json[] archiveRows(const RequestContext ctx, MtaArchive[] items) {
    long[string] users;
    foreach (m; ports.solutions.listSolutions(tenantOf(ctx), system))
      users[m.archiveId.value]++;
    return items.map!(e => archiveRow(e, users.get(e.id.value, 0))).array;
  }

  Json[] solutionRows(const RequestContext ctx, Mta[] items) {
    auto t = tenantOf(ctx);
    auto archives = ports.archives.list(t, system);
    return items.map!(e => solutionRow(e, e.isRunning ? updateFor(e, archives) : MtaArchive.init,
      e.solutionType == SolutionType.provided ? ports.solutions.countSubscribers(t, e.id) : 0)).array;
  }

  Json operationRowOf(MtaOperation o) {
    return operationRow(o, clock.now);
  }

  /// A read only set over a list and a get call.
  PortProvider readOnly(Json[] delegate(const RequestContext) @safe list, Json delegate(const RequestContext, string) @safe get) {
    auto p = new DelegateEntitySetProvider;
    p.onList = list;
    p.onGet = get;
    return new PortProvider(p);
  }

  Json[] tenantRows(const RequestContext ctx, TenantEntry[] items) {
    return items.map!((e) {
      auto tenant = TenantId(e.id.value);
      return tenantRow(e, TenantUsage(ports.solutions.listSolutions(tenant, system).length,
        ports.solutions.listSubscriptions(tenant, system).length, ports.users.listUsers(tenant).length));
    }).array;
  }

  Json[] roleRows(const RequestContext ctx, Role[] items) {
    long[string] users;
    foreach (u; ports.users.listUsers(tenantOf(ctx)))
      foreach (r; u.roles)
        users[r]++;
    return items.map!(r => roleRow(r, users.get(r.id.value, 0))).array;
  }

  Json userRowOf(TenantId t, UserAccount u) {
    return userRow(u, ports.users.scopesOf(t, u), clock.now);
  }

  // ── entity sets ─────────────────────────────────────────────────────────
  engine.provide("MtaArchives", resourceProvider(cast(IManageResource!(MtaArchive, MtaArchiveId, ArchiveInput))
      ports.archives, &archiveRows));
  engine.provide("Mtas", readOnly((ctx) => solutionRows(ctx, ports.solutions.listSolutions(tenantOf(ctx), caller(ctx))),
      (ctx, key) => solutionRows(ctx, [ports.solutions.getSolution(tenantOf(ctx), MtaId(key), caller(ctx))])[0]));
  engine.provide("MtaOperations", readOnly((ctx) => ports.operations.list(tenantOf(ctx), caller(ctx))
      .map!(o => operationRowOf(o)).array, (ctx, key) => operationRowOf(ports.operations.get(tenantOf(ctx),
      MtaOperationId(key), caller(ctx)))));
  engine.provide("MtaSubscriptions", readOnly((ctx) => ports.solutions.listSubscriptions(tenantOf(ctx), caller(ctx))
      .map!(s => subscriptionRow(s)).array, (ctx, key) => subscriptionRow(ports.solutions.getSubscription(tenantOf(ctx),
      MtaSubscriptionId(key), caller(ctx)))));
  Json[] offers(const RequestContext ctx) {
    auto mine = ports.solutions.listSubscriptions(tenantOf(ctx), system);
    return ports.solutions.listProvided(tenantOf(ctx), caller(ctx)).map!(m => providedSolutionRow(m,
      mine.any!(s => s.isInUse && s.providerTenantId == m.tenantId && s.providerSolutionId == m.id))).array;
  }

  engine.provide("ProvidedSolutions", readOnly(&offers, (ctx, key) {
      foreach (row; offers(ctx))
        if (row["id"].get!string == key)
          return row;
      throw SolutionLifecycleException.notFound("solution", key);
    }));
  engine.provide("Tenants", resourceProvider(
      cast(IManageResource!(TenantEntry, TenantEntryId, TenantInput)) ports.tenants, &tenantRows));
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

  action("DeployMta", (ctx, p) => operationRowOf(ports.solutions.deploy(deployRequestOf(ctx, engine.enforceScopes, p))));
  action("UpdateMta", (ctx, p) => operationRowOf(ports.solutions.update(updateMtaRequestOf(ctx, engine.enforceScopes, p))));
  action("UndeployMta", (ctx, p) => operationRowOf(ports.solutions.undeploy(tenantOf(ctx), MtaId(idParam(p)), caller(ctx))));
  action("PollOperation", (ctx, p) => operationRowOf(ports.operations.poll(tenantOf(ctx), MtaOperationId(idParam(p)),
      caller(ctx))));
  action("AbortOperation", (ctx, p) => operationRowOf(ports.operations.abort(tenantOf(ctx), MtaOperationId(idParam(p)),
      caller(ctx))));
  action("SubscribeMta", (ctx, p) => operationRowOf(ports.solutions.subscribe(subscribeRequestOf(ctx,
      engine.enforceScopes, p))));
  action("UnsubscribeMta", (ctx, p) => operationRowOf(ports.solutions.unsubscribe(tenantOf(ctx),
      MtaSubscriptionId(idParam(p)), caller(ctx))));
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx))));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
