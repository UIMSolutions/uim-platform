/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API and the CLI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI) a trusted caller.
module uim.platform.snowflake.presentation.odata.engine;

import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates SnowflakeException.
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
class SnowflakeODataEngine : ODataEngine {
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

ODataEngine snowflakeEngine(SnowflakePorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new SnowflakeODataEngine(snowflakeModel());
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

  /// id → name of the accounts, for the rows of what lives in them.
  string[string] accountNames(TenantId t) {
    string[string] names;
    foreach (e; ports.accounts.list(t, system))
      names[e.id.value] = e.name;
    return names;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] accountRows(const RequestContext ctx, SnowflakeAccount[] items) {
    auto t = tenantOf(ctx);
    AccountFacts[string] facts;
    ref AccountFacts factsOf(SnowflakeAccountId id) {
      if (id.value !in facts)
        facts[id.value] = AccountFacts.init;
      return facts[id.value];
    }

    foreach (c; ports.connectors.list(t, system))
      factsOf(c.accountId).connectors++;
    foreach (w; ports.warehouses.list(t, system)) {
      factsOf(w.accountId).warehouses++;
      if (w.status.isRunning)
        factsOf(w.accountId).runningWarehouses++;
      factsOf(w.accountId).creditsPerHour += w.credits;
    }
    foreach (d; ports.databases.list(t, system))
      if (!d.isDropped)
        factsOf(d.accountId).databases++;
    foreach (s; ports.shares.list(t, system))
      factsOf(s.accountId).shares++;
    foreach (r; ports.snowflakeRoles.list(t, system))
      factsOf(r.accountId).snowflakeRoles++;
    return items.map!(e => accountRow(e, factsOf(e.id))).array;
  }

  Json[] connectorRows(const RequestContext ctx, ZerocopyConnector[] items) {
    auto t = tenantOf(ctx);
    auto accounts = accountNames(t);
    long[string] shares;
    foreach (s; ports.shares.list(t, system))
      shares[s.connectorId.value]++;
    return items.map!(e => connectorRow(e, accounts.get(e.accountId.value, ""), shares.get(e.id.value, 0))).array;
  }

  Json[] warehouseRows(const RequestContext ctx, SnowflakeWarehouse[] items) {
    auto accounts = accountNames(tenantOf(ctx));
    return items.map!(e => warehouseRow(e, accounts.get(e.accountId.value, ""))).array;
  }

  Json[] databaseRows(const RequestContext ctx, SnowflakeDatabase[] items) {
    auto accounts = accountNames(tenantOf(ctx));
    return items.map!(e => databaseRow(e, accounts.get(e.accountId.value, ""))).array;
  }

  Json[] shareRows(const RequestContext ctx, DataProductShare[] items) {
    auto t = tenantOf(ctx);
    auto accounts = accountNames(t);
    string[string] connectors;
    foreach (c; ports.connectors.list(t, system))
      connectors[c.id.value] = c.name;
    auto at = clock.now;
    return items.map!(e => shareRow(e, accounts.get(e.accountId.value, ""), connectors.get(e.connectorId.value, ""), at)).array;
  }

  Json[] snowflakeRoleRows(const RequestContext ctx, SnowflakeRole[] items) {
    auto accounts = accountNames(tenantOf(ctx));
    return items.map!(e => snowflakeRoleRow(e, accounts.get(e.accountId.value, ""))).array;
  }

  Json[] requestRows(const RequestContext ctx, ProvisioningRequest[] items) {
    auto accounts = accountNames(tenantOf(ctx));
    return items.map!(e => requestRow(e, accounts.get(e.resultAccountId.value, ""))).array;
  }

  Json[] tenantRows(const RequestContext ctx, TenantEntry[] items) {
    return items.map!((e) {
      auto tenant = TenantId(e.id.value);
      return tenantRow(e, TenantUsage(ports.accounts.list(tenant, system).length,
        ports.warehouses.list(tenant, system).length,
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
  engine.provide("Accounts", resourceProvider(cast(IManageResource!(SnowflakeAccount, SnowflakeAccountId, AccountInput)) ports.accounts,
      &accountRows));
  engine.provide("Connectors", resourceProvider(cast(IManageResource!(ZerocopyConnector, ZerocopyConnectorId, ConnectorInput)) ports.connectors,
      &connectorRows));
  engine.provide("Warehouses", resourceProvider(cast(IManageResource!(SnowflakeWarehouse, SnowflakeWarehouseId, WarehouseInput)) ports.warehouses,
      &warehouseRows));
  engine.provide("Databases", resourceProvider(cast(IManageResource!(SnowflakeDatabase, SnowflakeDatabaseId, DatabaseInput)) ports.databases,
      &databaseRows));
  engine.provide("Shares", resourceProvider(cast(IManageResource!(DataProductShare, DataProductShareId, ShareInput)) ports.shares,
      &shareRows));
  engine.provide("SnowflakeRoles", resourceProvider(cast(IManageResource!(SnowflakeRole, SnowflakeRoleId, SnowflakeRoleInput)) ports.snowflakeRoles,
      &snowflakeRoleRows));
  engine.provide("ProvisioningRequests", resourceProvider(cast(IManageResource!(ProvisioningRequest, ProvisioningRequestId, RequestInput)) ports.requests,
      &requestRows));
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

  action("ActivateAccount", (ctx, p) => accountRows(ctx, [
      ports.accounts.activate(tenantOf(ctx), SnowflakeAccountId(idParam(p)), textOf(p, "organizationUrl"), textOf(p, "activationUrl"), caller(ctx))
    ])[0]);
  action("SuspendAccount", (ctx, p) => accountRows(ctx, [
      ports.accounts.suspend(tenantOf(ctx), SnowflakeAccountId(idParam(p)), caller(ctx))
    ])[0]);
  action("EnrollConnector", (ctx, p) => connectorRows(ctx, [
      ports.connectors.enroll(tenantOf(ctx), ZerocopyConnectorId(idParam(p)), textOf(p, "bdcTenantId"), caller(ctx))
    ])[0]);
  action("RevokeConnector", (ctx, p) => connectorRows(ctx, [
      ports.connectors.revoke(tenantOf(ctx), ZerocopyConnectorId(idParam(p)), caller(ctx))
    ])[0]);
  action("StartWarehouse", (ctx, p) => warehouseRows(ctx, [
      ports.warehouses.start(tenantOf(ctx), SnowflakeWarehouseId(idParam(p)), caller(ctx))
    ])[0]);
  action("SuspendWarehouse", (ctx, p) => warehouseRows(ctx, [
      ports.warehouses.suspend(tenantOf(ctx), SnowflakeWarehouseId(idParam(p)), caller(ctx))
    ])[0]);
  action("DropDatabase", (ctx, p) => databaseRows(ctx, [
      ports.databases.drop(tenantOf(ctx), SnowflakeDatabaseId(idParam(p)), caller(ctx))
    ])[0]);
  action("RestoreDatabase", (ctx, p) => databaseRows(ctx, [
      ports.databases.restore(tenantOf(ctx), SnowflakeDatabaseId(idParam(p)), caller(ctx))
    ])[0]);
  action("SyncShare", (ctx, p) => shareRows(ctx, [
      ports.shares.sync(tenantOf(ctx), DataProductShareId(idParam(p)), caller(ctx))
    ])[0]);
  action("RevokeShare", (ctx, p) => shareRows(ctx, [
      ports.shares.revoke(tenantOf(ctx), DataProductShareId(idParam(p)), caller(ctx))
    ])[0]);
  action("ProcessRequest", (ctx, p) => requestRows(ctx, [
      ports.requests.process(tenantOf(ctx), ProvisioningRequestId(idParam(p)), caller(ctx))
    ])[0]);
  action("CompleteRequest", (ctx, p) => requestRows(ctx, [
      ports.requests.complete(tenantOf(ctx), ProvisioningRequestId(idParam(p)), textOf(p, "resultAccountId"), caller(ctx))
    ])[0]);
  action("FailRequest", (ctx, p) => requestRows(ctx, [
      ports.requests.fail(tenantOf(ctx), ProvisioningRequestId(idParam(p)), textOf(p, "errorMessage"), caller(ctx))
    ])[0]);
  action("CancelRequest", (ctx, p) => requestRows(ctx, [
      ports.requests.cancel(tenantOf(ctx), ProvisioningRequestId(idParam(p)), caller(ctx))
    ])[0]);
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx), clock.now)));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
