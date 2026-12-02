/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API, the CLI and the GUI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI, GUI) a trusted caller.
module uim.platform.responsibility.presentation.odata.engine;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates ResponsibilityException.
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
class RspODataEngine : ODataEngine {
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

ODataEngine responsibilityEngine(RspPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new RspODataEngine(responsibilityModel());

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

  string[string] workspaceNames(TenantId t) {
    string[string] names;
    foreach (w; ports.workspaces.list(t, system))
      names[w.id.value] = w.name;
    return names;
  }

  /// Number of entities per value of a key.
  long[string] countBy(E)(E[] items, scope string delegate(const E) @safe key) {
    long[string] n;
    foreach (x; items)
      n[key(x)]++;
    return n;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] workspaceRows(TenantId t, Workspace[] items) {
    WorkspaceCounts[string] counts;
    void add(string ws, scope void delegate(ref WorkspaceCounts) @safe f) {
      auto c = counts.get(ws, WorkspaceCounts.init);
      f(c);
      counts[ws] = c;
    }

    foreach (c; ports.clusters.list(t, system))
      add(c.workspaceId.value, (ref WorkspaceCounts x) {
        x.clusters++;
        if (c.state == ClusterState.running)
          x.runningClusters++;
      });
    foreach (w; ports.warehouses.list(t, system))
      add(w.workspaceId.value, (ref WorkspaceCounts x) { x.warehouses++; });
    foreach (n; ports.notebooks.list(t, system))
      add(n.workspaceId.value, (ref WorkspaceCounts x) { x.notebooks++; });
    foreach (j; ports.jobs.list(t, system))
      add(j.workspaceId.value, (ref WorkspaceCounts x) { x.jobs++; });
    return items.map!(w => workspaceRow(w, counts.get(w.id.value, WorkspaceCounts.init))).array;
  }

  Json[] clusterRows(TenantId t, Cluster[] items) {
    auto names = workspaceNames(t);
    auto jobs = countBy!Job(ports.jobs.list(t, system), (const Job j) => j.clusterId.value);
    return items.map!(c => clusterRow(c, names.get(c.workspaceId.value, ""), jobs.get(c.id.value, 0))).array;
  }

  Json[] warehouseRows(TenantId t, SqlWarehouse[] items) {
    string[string] names, urls;
    foreach (w; ports.workspaces.list(t, system)) {
      names[w.id.value] = w.name;
      urls[w.id.value] = w.effectiveUrl;
    }
    auto jobs = countBy!Job(ports.jobs.list(t, system), (const Job j) => j.warehouseId.value);
    return items.map!(w => warehouseRow(w, names.get(w.workspaceId.value, ""), urls.get(w.workspaceId.value, ""),
        jobs.get(w.id.value, 0))).array;
  }

  Json[] notebookRows(TenantId t, Notebook[] items) {
    auto names = workspaceNames(t);
    long[string] jobs;
    foreach (j; ports.jobs.list(t, system))
      if (j.taskType == JobTaskType.notebook)
        jobs[j.workspaceId.value ~ ":" ~ j.notebookPath]++;
    return items.map!(n => notebookRow(n, names.get(n.workspaceId.value, ""), jobs.get(n.workspaceId.value ~ ":" ~ n.path,
        0))).array;
  }

  Json[] jobRows(TenantId t, Job[] items) {
    auto names = workspaceNames(t);
    string[string] clusters, warehouses;
    foreach (c; ports.clusters.list(t, system))
      clusters[c.id.value] = c.name;
    foreach (w; ports.warehouses.list(t, system))
      warehouses[w.id.value] = w.name;
    JobFacts[string] facts;
    foreach (r; ports.runs.list(t, system)) {
      auto f = facts.get(r.jobId.value, JobFacts.init);
      f.runs++;
      if (r.isActive)
        f.activeRuns++;
      if (r.createdAt >= f.lastRunAt) {
        f.lastRunAt = r.createdAt;
        f.lastRunState = cast(string) r.state;
      }
      facts[r.jobId.value] = f;
    }
    return items.map!((j) {
      auto f = facts.get(j.id.value, JobFacts.init);
      f.workspaceName = names.get(j.workspaceId.value, "");
      f.clusterName = clusters.get(j.clusterId.value, "");
      f.warehouseName = warehouses.get(j.warehouseId.value, "");
      return jobRow(j, f);
    }).array;
  }

  Json[] runRows(TenantId t, JobRun[] items) {
    string[string] names;
    int[string] retries;
    foreach (j; ports.jobs.list(t, system)) {
      names[j.id.value] = j.name;
      retries[j.id.value] = j.maxRetries;
    }
    auto now = clock.now;
    return items.map!(r => runRow(r, names.get(r.jobId.value, ""), retries.get(r.jobId.value, 0), now)).array;
  }

  Json[] tableRows(TenantId t, DeltaTable[] items) {
    auto names = workspaceNames(t);
    return items.map!(x => tableRow(x, names.get(x.workspaceId.value, ""))).array;
  }

  Json[] dataProductRows(TenantId t, DataProduct[] items) {
    auto names = workspaceNames(t);
    return items.map!(d => dataProductRow(d, names.get(d.workspaceId.value, ""))).array;
  }

  Json[] experimentRows(TenantId t, MlExperiment[] items) {
    auto names = workspaceNames(t);
    auto models = countBy!MlModel(ports.models.list(t, system), (const MlModel m) => m.experimentId.value);
    return items.map!(e => experimentRow(e, names.get(e.workspaceId.value, ""), models.get(e.id.value, 0))).array;
  }

  Json[] modelRows(TenantId t, MlModel[] items) {
    auto names = workspaceNames(t);
    string[string] experiments;
    foreach (e; ports.experiments.list(t, system))
      experiments[e.id.value] = e.name;
    return items.map!(m => modelRow(m, names.get(m.workspaceId.value, ""), experiments.get(m.experimentId.value, "")))
      .array;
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
  engine.provide("Workspaces", resourceProvider(
      cast(IManageResource!(Workspace, WorkspaceId, WorkspaceInput)) ports.workspaces, &workspaceRows));
  engine.provide("Clusters", resourceProvider(
      cast(IManageResource!(Cluster, ClusterId, ClusterInput)) ports.clusters, &clusterRows));
  engine.provide("Warehouses", resourceProvider(
      cast(IManageResource!(SqlWarehouse, SqlWarehouseId, WarehouseInput)) ports.warehouses, &warehouseRows));
  engine.provide("Notebooks", resourceProvider(
      cast(IManageResource!(Notebook, NotebookId, NotebookInput)) ports.notebooks, &notebookRows));
  engine.provide("Jobs", resourceProvider(cast(IManageResource!(Job, JobId, JobInput)) ports.jobs, &jobRows));
  engine.provide("Tables", resourceProvider(
      cast(IManageResource!(DeltaTable, DeltaTableId, TableInput)) ports.tables, &tableRows));
  engine.provide("DataProducts", resourceProvider(
      cast(IManageResource!(DataProduct, DataProductId, DataProductInput)) ports.dataProducts, &dataProductRows));
  engine.provide("Experiments", resourceProvider(
      cast(IManageResource!(MlExperiment, MlExperimentId, ExperimentInput)) ports.experiments, &experimentRows));
  engine.provide("Models", resourceProvider(
      cast(IManageResource!(MlModel, MlModelId, ModelInput)) ports.models, &modelRows));
  engine.provide("Roles", resourceProvider(cast(IManageResource!(Role, RoleId, RoleInput)) ports.roles, &roleRows));

  auto runs = new DelegateEntitySetProvider;
  runs.onList = (const RequestContext ctx) => runRows(tenantOf(ctx), ports.runs.list(tenantOf(ctx), caller(ctx)));
  runs.onGet = (const RequestContext ctx, string key) => runRows(tenantOf(ctx), [
    ports.runs.get(tenantOf(ctx), JobRunId(key), caller(ctx))
  ])[0];
  runs.onRemove = (const RequestContext ctx, string key) {
    ports.runs.remove(tenantOf(ctx), JobRunId(key), caller(ctx));
  };
  engine.provide("Runs", new PortProvider(runs));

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

  Json one(R, E)(R rows, const RequestContext ctx, E e) {
    return rows(tenantOf(ctx), [e])[0];
  }

  action("SetWorkspaceStatus", (ctx, p) => one(&workspaceRows, ctx, ports.workspaces.setStatus(tenantOf(ctx),
      WorkspaceId(idParam(p)), idParam(p, "status"), caller(ctx))));
  action("StartCluster", (ctx, p) => one(&clusterRows, ctx, ports.clusters.start(tenantOf(ctx), ClusterId(idParam(p)),
      caller(ctx))));
  action("TerminateCluster", (ctx, p) => one(&clusterRows, ctx, ports.clusters.terminate(tenantOf(ctx),
      ClusterId(idParam(p)), caller(ctx))));
  action("RestartCluster", (ctx, p) => one(&clusterRows, ctx, ports.clusters.restart(tenantOf(ctx),
      ClusterId(idParam(p)), caller(ctx))));
  action("ResizeCluster", (ctx, p) => one(&clusterRows, ctx, ports.clusters.resize(tenantOf(ctx),
      ClusterId(idParam(p)), cast(int) longOf(p, "numWorkers", -1), caller(ctx))));
  action("StartWarehouse", (ctx, p) => one(&warehouseRows, ctx, ports.warehouses.start(tenantOf(ctx),
      SqlWarehouseId(idParam(p)), caller(ctx))));
  action("StopWarehouse", (ctx, p) => one(&warehouseRows, ctx, ports.warehouses.stop(tenantOf(ctx),
      SqlWarehouseId(idParam(p)), caller(ctx))));
  action("RunJob", (ctx, p) => one(&runRows, ctx, ports.jobs.run(tenantOf(ctx), JobId(idParam(p)),
      textOrJsonOf(p, "parameters"), caller(ctx))));
  action("CancelRun", (ctx, p) => one(&runRows, ctx, ports.runs.cancel(tenantOf(ctx), JobRunId(idParam(p)), caller(ctx))));
  action("RetryRun", (ctx, p) => one(&runRows, ctx, ports.runs.retry(tenantOf(ctx), JobRunId(idParam(p)), caller(ctx))));
  action("SetRunState", (ctx, p) => one(&runRows, ctx, ports.runs.setState(tenantOf(ctx), JobRunId(idParam(p)),
      idParam(p, "state"), textOf(p, "message"), caller(ctx))));
  action("SyncDataProduct", (ctx, p) => one(&dataProductRows, ctx, ports.dataProducts.sync(tenantOf(ctx),
      DataProductId(idParam(p)), caller(ctx))));
  action("TransitionModelStage", (ctx, p) => one(&modelRows, ctx, ports.models.transitionStage(tenantOf(ctx),
      MlModelId(idParam(p)), idParam(p, "stage"), caller(ctx))));
  action("RegisterModelVersion", (ctx, p) => one(&modelRows, ctx, ports.models.registerVersion(tenantOf(ctx),
      MlModelId(idParam(p)), textOf(p, "source"), caller(ctx))));
  action("RunHousekeeping", (ctx, p) => resultRow(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultRow(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultRow(seedDemoData(ports, tenantOf(ctx), actorOf(ctx))));

  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
