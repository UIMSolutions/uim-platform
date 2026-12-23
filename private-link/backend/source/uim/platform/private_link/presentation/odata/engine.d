/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API and the CLI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI) a trusted caller.
module uim.platform.private_link.presentation.odata.engine;

import uim.platform.private_link;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates PrivateLinkException.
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
class PrivateLinkODataEngine : ODataEngine {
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

ODataEngine privateLinkEngine(PrivateLinkPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new PrivateLinkODataEngine(privateLinkModel());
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

  /// Instance id → name, for the rows of endpoints and bindings.
  string[string] instanceNames(TenantId t) {
    string[string] names;
    foreach (i; ports.instances.list(t, system))
      names[i.id.value] = i.name;
    return names;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] instanceRows(const RequestContext ctx, ServiceInstance[] items) {
    auto t = tenantOf(ctx);
    PrivateEndpoint[][string] endpoints;
    foreach (e; ports.endpoints.list(t, system))
      endpoints[e.serviceInstanceId.value] ~= e;
    long[string] active;
    foreach (b; ports.bindings.list(t, system))
      if (b.isActive)
        active[b.serviceInstanceId.value]++;
    return items.map!((i) {
      auto own = endpoints.get(i.id.value, null);
      return instanceRow(i, InstanceFacts(currentEndpoint(own), own.length, active.get(i.id.value, 0)));
    }).array;
  }

  Json[] endpointRows(const RequestContext ctx, PrivateEndpoint[] items) {
    auto t = tenantOf(ctx);
    auto names = instanceNames(t);
    long[string] active;
    foreach (b; ports.bindings.list(t, system))
      if (b.isActive)
        active[b.privateEndpointId.value]++;
    return items.map!(e => endpointRow(e, names.get(e.serviceInstanceId.value, ""), active.get(e.id.value, 0))).array;
  }

  Json[] bindingRows(const RequestContext ctx, ServiceBinding[] items) {
    auto names = instanceNames(tenantOf(ctx));
    return items.map!(b => bindingRow(b, names.get(b.serviceInstanceId.value, ""))).array;
  }

  Json instanceRowOf(const RequestContext ctx, ServiceInstance i) {
    return instanceRows(ctx, [i])[0];
  }

  Json endpointRowOf(const RequestContext ctx, PrivateEndpoint e) {
    return endpointRows(ctx, [e])[0];
  }

  Json[] tenantRows(const RequestContext ctx, TenantEntry[] items) {
    return items.map!((e) {
      auto tenant = TenantId(e.id.value);
      return tenantRow(e, TenantUsage(ports.instances.list(tenant, system).length,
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
  engine.provide("ServiceInstances", resourceProvider(cast(IManageResource!(ServiceInstance, ServiceInstanceId,
      InstanceInput)) ports.instances, &instanceRows));
  engine.provide("PrivateEndpoints", resourceProvider(cast(IManageResource!(PrivateEndpoint, PrivateEndpointId,
      EndpointInput)) ports.endpoints, &endpointRows));
  engine.provide("ServiceBindings", resourceProvider(cast(IManageResource!(ServiceBinding, ServiceBindingId,
      BindingInput)) ports.bindings, &bindingRows));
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

  action("ApproveEndpoint", (ctx, p) => endpointRowOf(ctx, ports.endpoints.approve(approveRequestOf(ctx,
      engine.enforceScopes, p))));
  action("RejectEndpoint", (ctx, p) => endpointRowOf(ctx, ports.endpoints.reject(tenantOf(ctx),
      PrivateEndpointId(idParam(p)), textOf(p, "message"), caller(ctx))));
  action("SetEndpointStatus", (ctx, p) => endpointRowOf(ctx, ports.endpoints.changeStatus(tenantOf(ctx),
      PrivateEndpointId(idParam(p)), idParam(p, "status"), textOf(p, "message"), caller(ctx))));
  action("SuspendInstance", (ctx, p) => instanceRowOf(ctx, ports.instances.suspend(tenantOf(ctx),
      ServiceInstanceId(idParam(p)), textOf(p, "reason"), caller(ctx))));
  action("ResumeInstance", (ctx, p) => instanceRowOf(ctx, ports.instances.resume(tenantOf(ctx),
      ServiceInstanceId(idParam(p)), caller(ctx))));
  action("ResolveInstance", (ctx, p) => endpointRowOf(ctx, ports.instances.resolve(tenantOf(ctx),
      ServiceInstanceId(idParam(p)), caller(ctx))));
  action("RevokeBinding", (ctx, p) => bindingRows(ctx, [ports.bindings.revoke(tenantOf(ctx),
      ServiceBindingId(idParam(p)), caller(ctx))])[0]);
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx), clock.now)));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
