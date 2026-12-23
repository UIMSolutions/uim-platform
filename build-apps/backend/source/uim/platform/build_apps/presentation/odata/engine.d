/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API and the CLI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI) a trusted caller.
module uim.platform.build_apps.presentation.odata.engine;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates BuildAppsException.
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
class BuildAppsODataEngine : ODataEngine {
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

ODataEngine buildAppsEngine(BuildAppsPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new BuildAppsODataEngine(buildAppsModel());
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

  /// Application id → name, for the rows of their content.
  string[string] applicationNames(TenantId t) {
    string[string] names;
    foreach (a; ports.applications.list(t, system))
      names[a.id.value] = a.name;
    return names;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] applicationRows(const RequestContext ctx, Application[] items) {
    auto t = tenantOf(ctx);
    long[string] pages;
    foreach (p; ports.pages.list(t, system))
      pages[p.applicationId.value]++;
    auto members = ports.members.list(t, system);
    auto me = caller(ctx);
    return items.map!(a => applicationRow(a, pages.get(a.id.value, 0), projectRightsOf(members, a, me))).array;
  }

  Json[] componentRows(const RequestContext ctx, UIComponent[] items) {
    long[string] used;
    foreach (p; ports.pages.list(tenantOf(ctx), system))
      foreach (id; p.componentIds)
        used[id]++;
    return items.map!(c => componentRow(c, used.get(c.id.value, 0))).array;
  }

  Json[] contentRows(alias row, E)(const RequestContext ctx, E[] items) {
    auto names = applicationNames(tenantOf(ctx));
    return items.map!(e => row(e, names.get(e.applicationId.value, ""))).array;
  }

  Json buildRowOf(AppBuild b) {
    return buildRow(b, currentLanguage());
  }

  Json[] tenantRows(const RequestContext ctx, TenantEntry[] items) {
    return items.map!((e) {
      auto tenant = TenantId(e.id.value);
      return tenantRow(e, TenantUsage(ports.applications.list(tenant, system).length,
        ports.users.listUsers(tenant).length));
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
  engine.provide("Applications", resourceProvider(cast(IManageResource!(Application, ApplicationId, ApplicationInput)) ports.applications,
      &applicationRows));
  engine.provide("Pages", resourceProvider(cast(IManageResource!(Page, PageId, PageInput)) ports.pages,
      (const RequestContext ctx, Page[] items) => contentRows!pageRow(ctx, items)));
  engine.provide("Components", resourceProvider(cast(IManageResource!(UIComponent, UIComponentId, ComponentInput)) ports.components,
      &componentRows));
  engine.provide("DataEntities", resourceProvider(cast(IManageResource!(DataEntity, DataEntityId, EntityInput)) ports.entities,
      (const RequestContext ctx, DataEntity[] items) => contentRows!dataEntityRow(ctx, items)));
  engine.provide("Connections", resourceProvider(cast(IManageResource!(DataConnection, DataConnectionId, ConnectionInput)) ports.connections,
      (const RequestContext ctx, DataConnection[] items) => contentRows!connectionRow(ctx, items)));
  engine.provide("Flows", resourceProvider(cast(IManageResource!(LogicFlow, LogicFlowId, FlowInput)) ports.flows,
      (const RequestContext ctx, LogicFlow[] items) => contentRows!flowRow(ctx, items)));
  engine.provide("Members", resourceProvider(cast(IManageResource!(ProjectMember, ProjectMemberId, MemberInput)) ports.members,
      (const RequestContext ctx, ProjectMember[] items) => contentRows!memberRow(ctx, items)));
  engine.provide("Tenants", resourceProvider(
      cast(IManageResource!(TenantEntry, TenantEntryId, TenantInput)) ports.tenants, &tenantRows));
  engine.provide("Roles", resourceProvider(cast(IManageResource!(Role, RoleId, RoleInput)) ports.roles, &roleRows));

  auto builds = new DelegateEntitySetProvider;
  builds.onList = (const RequestContext ctx) => ports.builds.list(tenantOf(ctx), caller(ctx)).map!(b => buildRowOf(b)).array;
  builds.onGet = (const RequestContext ctx, string key) => buildRowOf(ports.builds.get(tenantOf(ctx), AppBuildId(key),
      caller(ctx)));
  builds.onRemove = (const RequestContext ctx, string key) {
    ports.builds.remove(tenantOf(ctx), AppBuildId(key), caller(ctx));
  };
  engine.provide("Builds", new PortProvider(builds));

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

  action("CheckApplication", (ctx, p) => checkRow(ports.builds.check(tenantOf(ctx), ApplicationId(idParam(p)), caller(ctx)),
      currentLanguage()));
  action("StartBuild", (ctx, p) => buildRowOf(ports.builds.start(buildRequestOf(ctx, engine.enforceScopes, p))));
  action("DeployBuild", (ctx, p) => buildRowOf(ports.builds.deploy(tenantOf(ctx), AppBuildId(idParam(p)),
      textOf(p, "deployUrl"), caller(ctx))));
  action("WithdrawBuild", (ctx, p) => buildRowOf(ports.builds.withdraw(tenantOf(ctx), AppBuildId(idParam(p)), caller(ctx))));
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx), clock.now)));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
