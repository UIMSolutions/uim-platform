/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API, the CLI and the GUI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI, GUI) a trusted caller.
module uim.platform.automation_pilot.presentation.odata.engine;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates AutomationPilotException.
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
class AplODataEngine : ODataEngine {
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

ODataEngine automationPilotEngine(AplPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new AplODataEngine(automationPilotModel());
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

  string[string] namesOf(E)(E[] items) {
    string[string] names;
    foreach (x; items)
      names[x.id.value] = x.name;
    return names;
  }

  string[string] projectNames(TenantId t) {
    return namesOf(ports.projects.list(t, system));
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] projectRows(TenantId t, Project[] items) {
    auto templates = namesOf(ports.templates.list(t, system));
    ProjectFacts[string] facts;
    foreach (p; items)
      facts[p.id.value] = ProjectFacts(templates.get(p.templateId.value, ""));
    foreach (p; ports.pipelines.list(t, system))
      if (auto f = p.projectId.value in facts)
        f.pipelines++;
    foreach (b; ports.bindings.list(t, system))
      if (auto f = b.projectId.value in facts)
        f.bindings++;
    foreach (j; ports.jobs.list(t, system))
      if (auto f = j.projectId.value in facts)
        if (f.lastJob.id.value.length == 0 || j.startedAt > f.lastJob.startedAt)
          f.lastJob = j;
    foreach (d; ports.deployments.list(t, system))
      if (auto f = d.projectId.value in facts) {
        if (d.isActive && isProduction(d.landscape))
          f.productionVersion = d.version_;
        if (d.isPending)
          f.pendingReleases++;
      }
    return items.map!(p => projectRow(p, facts[p.id.value])).array;
  }

  Json[] templateRows(TenantId t, ProjectTemplate[] items) {
    long[string] used;
    foreach (p; ports.projects.list(t, system))
      used[p.templateId.value]++;
    return items.map!(x => templateRow(x, used.get(x.id.value, 0))).array;
  }

  Json[] devSpaceRows(TenantId t, DevSpace[] items) {
    auto projects = projectNames(t);
    return items.map!(d => devSpaceRow(d, projects.get(d.projectId.value, ""), t.value)).array;
  }

  Json[] bindingRows(TenantId t, ServiceBinding[] items) {
    auto projects = projectNames(t);
    return items.map!(b => bindingRow(b, projects.get(b.projectId.value, ""))).array;
  }

  Json[] generationRows(TenantId t, Generation[] items) {
    auto projects = projectNames(t);
    return items.map!(g => generationRow(g, projects.get(g.projectId.value, ""))).array;
  }

  Json[] pipelineRows(TenantId t, Pipeline[] items) {
    auto projects = projectNames(t);
    BuildJob[string] last;
    foreach (j; ports.jobs.list(t, system)) {
      auto l = j.pipelineId.value in last;
      if (l is null || j.number > l.number)
        last[j.pipelineId.value] = j;
    }
    return items.map!(p => pipelineRow(p, projects.get(p.projectId.value, ""), last.get(p.id.value, BuildJob.init)))
      .array;
  }

  Json[] jobRows(TenantId t, BuildJob[] items) {
    auto projects = projectNames(t);
    auto pipelines = namesOf(ports.pipelines.list(t, system));
    auto at = clock.now;
    return items.map!(j => jobRow(j, projects.get(j.projectId.value, ""), pipelines.get(j.pipelineId.value, ""), at))
      .array;
  }

  Json[] deploymentRows(TenantId t, Deployment[] items) {
    auto projects = projectNames(t);
    string[string] jobs;
    foreach (j; ports.jobs.list(t, system))
      jobs[j.id.value] = jobTitle(projects.get(j.projectId.value, ""), j.number);
    return items.map!(d => deploymentRow(d, projects.get(d.projectId.value, ""), jobs.get(d.jobId.value, ""))).array;
  }

  Json[] tenantRows(TenantId t, TenantEntry[] items) {
    return items.map!((e) {
      auto tenant = TenantId(e.id.value);
      return tenantRow(e, TenantUsage(ports.projects.list(tenant, system).length,
        ports.devSpaces.list(tenant, system).length, ports.users.listUsers(tenant).length));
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
  engine.provide("Projects", resourceProvider(
      cast(IManageResource!(Project, ProjectId, ProjectInput)) ports.projects, &projectRows));
  engine.provide("Templates", resourceProvider(
      cast(IManageResource!(ProjectTemplate, TemplateId, TemplateInput)) ports.templates, &templateRows));
  engine.provide("DevSpaces", resourceProvider(
      cast(IManageResource!(DevSpace, DevSpaceId, DevSpaceInput)) ports.devSpaces, &devSpaceRows));
  engine.provide("Bindings", resourceProvider(
      cast(IManageResource!(ServiceBinding, BindingId, BindingInput)) ports.bindings, &bindingRows));
  engine.provide("Generations", resourceProvider(
      cast(IManageResource!(Generation, GenerationId, GenerationInput)) ports.generations, &generationRows));
  engine.provide("Pipelines", resourceProvider(
      cast(IManageResource!(Pipeline, PipelineId, PipelineInput)) ports.pipelines, &pipelineRows));
  engine.provide("Tenants", resourceProvider(
      cast(IManageResource!(TenantEntry, TenantEntryId, TenantInput)) ports.tenants, &tenantRows));
  engine.provide("Roles", resourceProvider(cast(IManageResource!(Role, RoleId, RoleInput)) ports.roles, &roleRows));

  auto jobs = new DelegateEntitySetProvider;
  jobs.onList = (const RequestContext ctx) => jobRows(tenantOf(ctx), ports.jobs.list(tenantOf(ctx), caller(ctx)));
  jobs.onGet = (const RequestContext ctx, string key) => jobRows(tenantOf(ctx), [
    ports.jobs.get(tenantOf(ctx), BuildJobId(key), caller(ctx))
  ])[0];
  engine.provide("BuildJobs", new PortProvider(jobs));
  auto deployments = new DelegateEntitySetProvider;
  deployments.onList = (const RequestContext ctx) => deploymentRows(tenantOf(ctx), ports.deployments.list(tenantOf(ctx),
      caller(ctx)));
  deployments.onGet = (const RequestContext ctx, string key) => deploymentRows(tenantOf(ctx), [
    ports.deployments.get(tenantOf(ctx), DeploymentId(key), caller(ctx))
  ])[0];
  engine.provide("Deployments", new PortProvider(deployments));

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

  action("RunPipeline", (ctx, p) => one(&jobRows, ctx, ports.pipelines.run(tenantOf(ctx), PipelineId(idParam(p,
      "pipelineId")), textOf(p, "commitId"), PipelineTrigger.manual, caller(ctx))));
  action("ReportStage", (ctx, p) => one(&jobRows, ctx, ports.jobs.report(tenantOf(ctx), BuildJobId(idParam(p)),
      idParam(p, "outcome"), textOf(p, "message"), caller(ctx))));
  action("CancelJob", (ctx, p) => one(&jobRows, ctx, ports.jobs.cancel(tenantOf(ctx), BuildJobId(idParam(p)),
      textOf(p, "message"), caller(ctx))));
  action("DeployBuild", (ctx, p) => one(&deploymentRows, ctx, ports.deployments.deploy(DeployCommand(tenantOf(ctx),
      caller(ctx), idParam(p, "jobId"), textOf(p, "platform"), textOf(p, "landscape"), textOf(p, "note")))));
  action("DecideDeployment", (ctx, p) => one(&deploymentRows, ctx, ports.deployments.decide(tenantOf(ctx),
      DeploymentId(idParam(p)), idParam(p, "decision"), textOf(p, "note"), caller(ctx))));
  action("RollbackDeployment", (ctx, p) => one(&deploymentRows, ctx, ports.deployments.rollback(tenantOf(ctx),
      DeploymentId(idParam(p)), textOf(p, "note"), caller(ctx))));
  action("StartDevSpace", (ctx, p) => one(&devSpaceRows, ctx, ports.devSpaces.start(tenantOf(ctx),
      DevSpaceId(idParam(p)), caller(ctx))));
  action("StopDevSpace", (ctx, p) => one(&devSpaceRows, ctx, ports.devSpaces.stop(tenantOf(ctx),
      DevSpaceId(idParam(p)), caller(ctx))));
  action("DecideGeneration", (ctx, p) => one(&generationRows, ctx, ports.generations.decide(tenantOf(ctx),
      GenerationId(idParam(p)), idParam(p, "decision"), caller(ctx))));
  action("LoadTemplateCatalog", (ctx, p) => Json(["templates": Json(ports.templates.loadCatalog(tenantOf(ctx),
      caller(ctx)))]));
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx), clock.now)));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
