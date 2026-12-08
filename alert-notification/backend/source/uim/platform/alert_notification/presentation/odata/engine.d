/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API, the CLI and the GUI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI, GUI) a trusted caller.
module uim.platform.alert_notification.presentation.odata.engine;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates AlertNotificationException.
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
class AnsODataEngine : ODataEngine {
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

ODataEngine redisEngine(AnsPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new AnsODataEngine(redisModel());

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

  string[string] instanceNames(TenantId t) {
    return namesOf(ports.instances.list(t, system));
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] planRows(TenantId t, ServicePlan[] items) {
    long[string] instances;
    foreach (i; ports.instances.list(t, system))
      if (!i.isDeleted)
        instances[i.planId.value]++;
    return items.map!(p => planRow(p, instances.get(p.id.value, 0))).array;
  }

  Json[] instanceRows(TenantId t, ServiceInstance[] items) {
    auto plans = namesOf(ports.plans.list(t, system));
    auto at = clock.now;
    InstanceFacts[string] facts;
    InstanceFacts* factsOf(string id) {
      if (id !in facts)
        facts[id] = InstanceFacts.init;
      return &facts[id];
    }

    foreach (e; ports.cacheEntries.list(t, system)) {
      auto f = factsOf(e.instanceId.value);
      f.keys++;
      f.usedBytes += e.sizeBytes;
    }
    foreach (b; ports.bindings.list(t, system))
      if (b.isUsableAt(at))
        factsOf(b.instanceId.value).bindings++;
    foreach (r; ports.accessRules.list(t, system))
      factsOf(r.instanceId.value).accessRules++;
    foreach (b; ports.backups.list(t, system))
      factsOf(b.instanceId.value).backups++;
    return items.map!((i) {
      auto f = facts.get(i.id.value, InstanceFacts.init);
      f.planName = plans.get(i.planId.value, "");
      return instanceRow(i, f);
    }).array;
  }

  Json[] bindingRows(TenantId t, ServiceBinding[] items) {
    auto names = instanceNames(t);
    auto at = clock.now;
    return items.map!(b => bindingRow(b, names.get(b.instanceId.value, ""), at)).array;
  }

  Json[] accessRuleRows(TenantId t, AccessRule[] items) {
    auto names = instanceNames(t);
    return items.map!(r => accessRuleRow(r, names.get(r.instanceId.value, ""))).array;
  }

  Json[] backupRows(TenantId t, Backup[] items) {
    auto names = instanceNames(t);
    return items.map!(b => backupRow(b, names.get(b.instanceId.value, ""))).array;
  }

  Json[] cacheEntryRows(TenantId t, CacheEntry[] items) {
    auto names = instanceNames(t);
    auto at = clock.now;
    return items.map!(e => cacheEntryRow(e, names.get(e.instanceId.value, ""), at)).array;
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
  engine.provide("ServicePlans", resourceProvider(
      cast(IManageResource!(ServicePlan, PlanId, PlanInput)) ports.plans, &planRows));
  engine.provide("ServiceInstances", resourceProvider(
      cast(IManageResource!(ServiceInstance, InstanceId, InstanceInput)) ports.instances, &instanceRows));
  engine.provide("ServiceBindings", resourceProvider(
      cast(IManageResource!(ServiceBinding, BindingId, BindingInput)) ports.bindings, &bindingRows));
  engine.provide("AccessRules", resourceProvider(
      cast(IManageResource!(AccessRule, AccessRuleId, AccessRuleInput)) ports.accessRules, &accessRuleRows));
  engine.provide("Backups", resourceProvider(
      cast(IManageResource!(Backup, BackupId, BackupInput)) ports.backups, &backupRows));
  engine.provide("CacheEntries", resourceProvider(
      cast(IManageResource!(CacheEntry, CacheEntryId, CacheEntryInput)) ports.cacheEntries, &cacheEntryRows));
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

  Json one(R, E)(R rows, const RequestContext ctx, E e) {
    return rows(tenantOf(ctx), [e])[0];
  }

  action("SetPlanStatus", (ctx, p) => one(&planRows, ctx, ports.plans.setStatus(tenantOf(ctx),
      PlanId(idParam(p)), idParam(p, "status"), caller(ctx))));
  action("SetInstanceStatus", (ctx, p) => one(&instanceRows, ctx, ports.instances.setStatus(tenantOf(ctx),
      InstanceId(idParam(p)), idParam(p, "status"), textOf(p, "message"), caller(ctx))));
  action("FlushInstance", (ctx, p) => resultJson(ports.instances.flush(tenantOf(ctx),
      InstanceId(idParam(p)), caller(ctx))));
  action("ShowBindingCredentials", (ctx, p) => credentialsRow(ports.bindings.credentials(tenantOf(ctx),
      BindingId(idParam(p)), caller(ctx))));
  action("RotateBindingCredentials", (ctx, p) => credentialsRow(ports.bindings.rotate(tenantOf(ctx),
      BindingId(idParam(p)), caller(ctx))));
  action("RevokeBinding", (ctx, p) => one(&bindingRows, ctx, ports.bindings.revoke(tenantOf(ctx),
      BindingId(idParam(p)), caller(ctx))));
  action("CheckAccess", (ctx, p) {
    auto instance = idParam(p, "instanceId");
    auto address = idParam(p, "address");
    return accessDecisionRow(ports.accessRules.check(tenantOf(ctx), InstanceId(instance), address, caller(ctx)),
      instance, address);
  });
  action("SetBackupStatus", (ctx, p) => one(&backupRows, ctx, ports.backups.setStatus(tenantOf(ctx),
      BackupId(idParam(p)), idParam(p, "status"), textOf(p, "message"), caller(ctx))));
  action("RestoreBackup", (ctx, p) => one(&backupRows, ctx, ports.backups.restore(tenantOf(ctx),
      BackupId(idParam(p)), caller(ctx))));
  action("LookupKey", (ctx, p) => one(&cacheEntryRows, ctx, ports.cacheEntries.lookup(tenantOf(ctx),
      InstanceId(idParam(p, "instanceId")), idParam(p, "key"), caller(ctx))));
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx))));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
