/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API and the CLI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI) a trusted caller.
module uim.platform.html_repository.presentation.odata.engine;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates HtmlRepositoryException.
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
class HtmlRepositoryODataEngine : ODataEngine {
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

/// contentRoot: the URL root of the content delivery (rows of the applications carry their content path).
ODataEngine htmlRepositoryEngine(HtmlRepositoryPorts ports, IClock clock, size_t maxPageSize = 0,
  string contentRoot = "/api/v1/html-repository/content") {
  auto engine = new HtmlRepositoryODataEngine(htmlRepositoryModel());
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

  /// Application id → name, for the rows of versions and routes.
  string[string] appNames(TenantId t) {
    string[string] names;
    foreach (a; ports.apps.list(t, system))
      names[a.id.value] = a.name;
    return names;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] hostRows(const RequestContext ctx, AppHost[] items) {
    auto t = tenantOf(ctx);
    long[string] apps;
    foreach (a; ports.apps.list(t, system))
      apps[a.appHostId.value]++;
    long[string] bytes;
    foreach (f; ports.files.list(t, system))
      bytes[f.appHostId.value] += f.size;
    return items.map!(h => hostRow(h, HostFacts(apps.get(h.id.value, 0), bytes.get(h.id.value, 0)))).array;
  }

  Json[] appRows(const RequestContext ctx, HtmlApp[] items) {
    auto t = tenantOf(ctx);
    string[string] hosts;
    foreach (h; ports.hosts.list(t, system))
      hosts[h.id.value] = h.name;
    AppVersion[][string] versions;
    foreach (v; ports.versions.list(t, system))
      versions[v.appId.value] ~= v;
    long[string] bytes, routes;
    foreach (f; ports.files.list(t, system))
      bytes[f.appId.value] += f.size;
    foreach (r; ports.routes.list(t, system))
      routes[r.appId.value]++;
    return items.map!((a) {
      auto own = versions.get(a.id.value, null);
      return appRow(a, AppFacts(hosts.get(a.appHostId.value, ""), own.length, latestVersionCode(own),
        bytes.get(a.id.value, 0), routes.get(a.id.value, 0)), contentRoot);
    }).array;
  }

  Json[] versionRows(const RequestContext ctx, AppVersion[] items) {
    auto names = appNames(tenantOf(ctx));
    return items.map!(v => versionRow(v, names.get(v.appId.value, ""))).array;
  }

  Json[] routeRows(const RequestContext ctx, AppRoute[] items) {
    auto t = tenantOf(ctx);
    string[string] names;
    bool[string] deployed;
    foreach (a; ports.apps.list(t, system)) {
      names[a.id.value] = a.name;
      if (a.isDeployed)
        deployed[a.id.value] = true;
    }
    return items.map!(r => routeRow(r, names.get(r.appId.value, ""), r.enabled && (r.appId.value in deployed) !is null))
      .array;
  }

  Json hostRowOf(const RequestContext ctx, AppHost h) {
    return hostRows(ctx, [h])[0];
  }

  Json versionRowOf(const RequestContext ctx, AppVersion v) {
    return versionRows(ctx, [v])[0];
  }

  Json[] tenantRows(const RequestContext ctx, TenantEntry[] items) {
    return items.map!((e) {
      auto tenant = TenantId(e.id.value);
      return tenantRow(e, TenantUsage(ports.hosts.list(tenant, system).length, ports.apps.list(tenant, system).length,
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
  engine.provide("AppHosts", resourceProvider(cast(IManageResource!(AppHost, AppHostId, AppHostInput)) ports.hosts,
      &hostRows));
  engine.provide("Apps", resourceProvider(cast(IManageResource!(HtmlApp, HtmlAppId, AppInput)) ports.apps, &appRows));
  engine.provide("AppVersions", resourceProvider(cast(IManageResource!(AppVersion, AppVersionId, VersionInput)) ports.versions,
      &versionRows));
  engine.provide("AppRoutes", resourceProvider(cast(IManageResource!(AppRoute, AppRouteId, RouteInput)) ports.routes,
      &routeRows));

  // files: JSON payloads carry text content (binary files: the upload endpoint)
  auto files = new DelegateEntitySetProvider;
  files.onList = (const RequestContext ctx) => ports.files.list(tenantOf(ctx), caller(ctx)).map!(f => fileRow(f)).array;
  files.onGet = (const RequestContext ctx, string key) => fileRow(ports.files.get(tenantOf(ctx), AppFileId(key),
      caller(ctx)));
  files.onCreate = (const RequestContext ctx, Json p) {
    UploadFileRequest r;
    r.tenantId = tenantOf(ctx);
    r.caller = caller(ctx);
    r.versionId = idParam(p, "versionId");
    r.path = idParam(p, "path");
    r.contentType = textOf(p, "contentType");
    r.content = cast(const(ubyte)[]) textOrJsonOf(p, "content");
    return fileRow(ports.files.upload(r));
  };
  files.onUpdate = (const RequestContext ctx, string key, Json p) {
    UpdateFileRequest r;
    r.tenantId = tenantOf(ctx);
    r.caller = caller(ctx);
    r.id = key;
    if (has(p, "path"))
      r.path = textOf(p, "path");
    if (has(p, "contentType"))
      r.contentType = textOf(p, "contentType");
    if (has(p, "content") && p["content"].type != Json.Type.null_)
      r.content = cast(const(ubyte)[]) textOrJsonOf(p, "content");
    return fileRow(ports.files.update(r));
  };
  files.onRemove = (const RequestContext ctx, string key) {
    ports.files.remove(tenantOf(ctx), AppFileId(key), caller(ctx));
  };
  engine.provide("AppFiles", new PortProvider(files));

  auto deployments = new DelegateEntitySetProvider;
  deployments.onList = (const RequestContext ctx) => ports.deployments.list(tenantOf(ctx), caller(ctx))
    .map!(d => deploymentRow(d)).array;
  deployments.onGet = (const RequestContext ctx, string key) => deploymentRow(ports.deployments.get(tenantOf(ctx),
      DeploymentId(key), caller(ctx)));
  engine.provide("Deployments", new PortProvider(deployments));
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

  action("SuspendHost", (ctx, p) => hostRowOf(ctx, ports.hosts.suspend(tenantOf(ctx), AppHostId(idParam(p)),
      textOf(p, "reason"), caller(ctx))));
  action("ResumeHost", (ctx, p) => hostRowOf(ctx, ports.hosts.resume(tenantOf(ctx), AppHostId(idParam(p)), caller(ctx))));
  action("DeployApp", (ctx, p) => deploymentRow(ports.apps.deploy(deployRequestOf(ctx, engine.enforceScopes, p))));
  action("UndeployApp", (ctx, p) => deploymentRow(ports.apps.undeploy(tenantOf(ctx), HtmlAppId(idParam(p)),
      textOf(p, "message"), caller(ctx))));
  action("ArchiveVersion", (ctx, p) => versionRowOf(ctx, ports.versions.archive(tenantOf(ctx), AppVersionId(idParam(p)),
      caller(ctx))));
  action("CopyVersion", (ctx, p) => versionRowOf(ctx, ports.versions.copy(tenantOf(ctx), AppVersionId(idParam(p)),
      idParam(p, "versionCode"), caller(ctx))));
  action("ResolveRoute", (ctx, p) => resultJson(ports.routes.resolve(tenantOf(ctx), idParam(p, "path"), caller(ctx))));
  action("PurgeContentCache", (ctx, p) => resultJson(ports.content.purgeCache(tenantOf(ctx), caller(ctx))));
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx), clock.now)));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
