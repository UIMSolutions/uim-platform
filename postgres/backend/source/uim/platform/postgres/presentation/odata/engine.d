/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API and the CLI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI) a trusted caller.
module uim.platform.postgres.presentation.odata.engine;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates PostgresException.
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
class PostgresODataEngine : ODataEngine {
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

ODataEngine postgresEngine(PostgresPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new PostgresODataEngine(postgresModel());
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

  /// id → instance, for the rows of what belongs to them.
  ServiceInstance[string] instancesOf(TenantId t) {
    ServiceInstance[string] all;
    foreach (e; ports.instances.list(t, system))
      all[e.id.value] = e;
    return all;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] planRows(const RequestContext ctx, ServicePlan[] items) {
    long[string] instances;
    foreach (i; ports.instances.list(tenantOf(ctx), system))
      instances[i.planId.value]++;
    return items.map!(e => planRow(e, instances.get(e.id.value, 0))).array;
  }

  Json[] instanceRows(const RequestContext ctx, ServiceInstance[] items) {
    auto t = tenantOf(ctx);
    string[string] plans;
    foreach (p; ports.plans.list(t, system))
      plans[p.id.value] = p.name;
    InstanceFacts[string] facts;
    foreach (b; ports.bindings.list(t, system))
      if (!b.status.isEnded)
        facts.require(b.instanceId.value).bindings++;
    foreach (u; ports.databaseUsers.list(t, system))
      facts.require(u.instanceId.value).databaseUsers++;
    foreach (x; ports.extensions.list(t, system))
      facts.require(x.instanceId.value).extensions++;
    foreach (b; ports.backupPolicies.list(t, system))
      facts.require(b.instanceId.value).backupEnabled = b.isEnabled;
    return items.map!((e) {
      auto f = facts.get(e.id.value, InstanceFacts.init);
      f.planName = plans.get(e.planId.value, "");
      return instanceRow(e, f);
    }).array;
  }

  Json[] bindingRows(const RequestContext ctx, ServiceBinding[] items) {
    auto instances = instancesOf(tenantOf(ctx));
    auto at = clock.now;
    return items.map!(e => bindingRow(e, instances.get(e.instanceId.value, ServiceInstance.init), at)).array;
  }

  Json[] backupPolicyRows(const RequestContext ctx, BackupPolicy[] items) {
    auto instances = instancesOf(tenantOf(ctx));
    auto at = clock.now;
    return items.map!(e => backupPolicyRow(e, instances.get(e.instanceId.value, ServiceInstance.init).name, at)).array;
  }

  Json[] maintenanceWindowRows(const RequestContext ctx, MaintenanceWindow[] items) {
    auto instances = instancesOf(tenantOf(ctx));
    auto at = clock.now;
    return items.map!(e => maintenanceWindowRow(e, instances.get(e.instanceId.value, ServiceInstance.init).name, at)).array;
  }

  Json[] childRows(E)(const RequestContext ctx, E[] items) {
    auto instances = instancesOf(tenantOf(ctx));
    return items.map!(e => childRow(e, instances.get(e.instanceId.value, ServiceInstance.init).name)).array;
  }

  Json[] tenantRows(const RequestContext ctx, TenantEntry[] items) {
    return items.map!((e) {
      auto tenant = TenantId(e.id.value);
      return tenantRow(e, TenantUsage(ports.instances.list(tenant, system).length,
        ports.bindings.list(tenant, system).count!(b => !b.status.isEnded),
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
  engine.provide("Plans", resourceProvider(
      cast(IManageResource!(ServicePlan, ServicePlanId, PlanInput)) ports.plans, &planRows));
  engine.provide("Instances", resourceProvider(
      cast(IManageResource!(ServiceInstance, ServiceInstanceId, InstanceInput)) ports.instances, &instanceRows));
  engine.provide("Bindings", resourceProvider(
      cast(IManageResource!(ServiceBinding, ServiceBindingId, BindingInput)) ports.bindings, &bindingRows));
  engine.provide("Configurations", resourceProvider(
      cast(IManageResource!(Configuration, ConfigurationId, ConfigurationInput)) ports.configurations, &childRows!Configuration));
  engine.provide("BackupPolicies", resourceProvider(
      cast(IManageResource!(BackupPolicy, BackupPolicyId, BackupPolicyInput)) ports.backupPolicies, &backupPolicyRows));
  engine.provide("DatabaseUsers", resourceProvider(
      cast(IManageResource!(DatabaseUser, DatabaseUserId, DatabaseUserInput)) ports.databaseUsers, &childRows!DatabaseUser));
  engine.provide("Extensions", resourceProvider(
      cast(IManageResource!(DatabaseExtension, DatabaseExtensionId, ExtensionInput)) ports.extensions, &childRows!DatabaseExtension));
  engine.provide("MaintenanceWindows", resourceProvider(
      cast(IManageResource!(MaintenanceWindow, MaintenanceWindowId, MaintenanceWindowInput)) ports.maintenanceWindows, &maintenanceWindowRows));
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

  action("ActivateInstance", (ctx, p) => instanceRows(ctx, [
      ports.instances.activate(tenantOf(ctx), ServiceInstanceId(idParam(p)), textOf(p, "host"), caller(ctx))
    ])[0]);
  action("StartInstance", (ctx, p) => instanceRows(ctx, [
      ports.instances.start(tenantOf(ctx), ServiceInstanceId(idParam(p)), caller(ctx))
    ])[0]);
  action("StopInstance", (ctx, p) => instanceRows(ctx, [
      ports.instances.stop(tenantOf(ctx), ServiceInstanceId(idParam(p)), caller(ctx))
    ])[0]);
  action("RevokeBinding", (ctx, p) => bindingRows(ctx, [
      ports.bindings.revoke(tenantOf(ctx), ServiceBindingId(idParam(p)), caller(ctx))
    ])[0]);
  action("RunBackup", (ctx, p) => backupPolicyRows(ctx, [
      ports.backupPolicies.run(tenantOf(ctx), BackupPolicyId(idParam(p)), textOf(p, "errorMessage"), caller(ctx))
    ])[0]);
  action("LockDatabaseUser", (ctx, p) => childRows!DatabaseUser(ctx, [
      ports.databaseUsers.lock(tenantOf(ctx), DatabaseUserId(idParam(p)), caller(ctx))
    ])[0]);
  action("UnlockDatabaseUser", (ctx, p) => childRows!DatabaseUser(ctx, [
      ports.databaseUsers.unlock(tenantOf(ctx), DatabaseUserId(idParam(p)), caller(ctx))
    ])[0]);
  action("EnableExtension", (ctx, p) => childRows!DatabaseExtension(ctx, [
      ports.extensions.enable(tenantOf(ctx), DatabaseExtensionId(idParam(p)), caller(ctx))
    ])[0]);
  action("DisableExtension", (ctx, p) => childRows!DatabaseExtension(ctx, [
      ports.extensions.disable(tenantOf(ctx), DatabaseExtensionId(idParam(p)), caller(ctx))
    ])[0]);
  action("StartMaintenance", (ctx, p) => maintenanceWindowRows(ctx, [
      ports.maintenanceWindows.start(tenantOf(ctx), MaintenanceWindowId(idParam(p)), caller(ctx))
    ])[0]);
  action("CompleteMaintenance", (ctx, p) => maintenanceWindowRows(ctx, [
      ports.maintenanceWindows.complete(tenantOf(ctx), MaintenanceWindowId(idParam(p)), caller(ctx))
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
