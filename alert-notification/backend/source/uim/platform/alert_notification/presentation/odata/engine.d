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

ODataEngine alertNotificationEngine(AnsPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new AnsODataEngine(alertNotificationModel());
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

  /// How many subscriptions use each condition / action.
  long[string] usage(bool conditions)(TenantId t) {
    long[string] n;
    foreach (s; ports.subscriptions.list(t, system))
      foreach (id; conditions ? s.conditionIds : s.actionIds)
        n[id]++;
    return n;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] conditionRows(TenantId t, Condition[] items) {
    auto used = usage!true(t);
    return items.map!(c => conditionRow(c, used.get(c.id.value, 0))).array;
  }

  Json[] actionRows(TenantId t, Action[] items) {
    auto used = usage!false(t);
    auto names = namesOf(ports.actions.list(t, system));
    return items.map!(a => actionRow(a, names.get(a.fallbackActionId, ""), used.get(a.id.value, 0))).array;
  }

  Json[] subscriptionRows(TenantId t, Subscription[] items) {
    auto conditions = namesOf(ports.conditions.list(t, system));
    auto actions = namesOf(ports.actions.list(t, system));
    auto at = clock.now;
    return items.map!(s => subscriptionRow(s, conditions, actions, at)).array;
  }

  Json[] eventRows(TenantId t, AlertEvent[] items) {
    auto subscriptions = namesOf(ports.subscriptions.list(t, system));
    return items.map!(e => eventRow(e, subscriptions)).array;
  }

  Json[] deliveryRows(TenantId t, Delivery[] items) {
    auto subscriptions = namesOf(ports.subscriptions.list(t, system));
    auto actions = namesOf(ports.actions.list(t, system));
    return items.map!(d => deliveryRow(d, subscriptions.get(d.subscriptionId.value, ""),
        actions.get(d.actionId.value, ""))).array;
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
  engine.provide("Conditions", resourceProvider(
      cast(IManageResource!(Condition, ConditionId, ConditionInput)) ports.conditions, &conditionRows));
  engine.provide("Actions", resourceProvider(
      cast(IManageResource!(Action, ActionId, ActionInput)) ports.actions, &actionRows));
  engine.provide("Subscriptions", resourceProvider(
      cast(IManageResource!(Subscription, SubscriptionId, SubscriptionInput)) ports.subscriptions, &subscriptionRows));
  engine.provide("Events", resourceProvider(
      cast(IManageResource!(AlertEvent, AlertEventId, EventInput)) ports.events, &eventRows));
  auto deliveries = new DelegateEntitySetProvider;
  deliveries.onList = (const RequestContext ctx) => deliveryRows(tenantOf(ctx),
    ports.deliveries.list(tenantOf(ctx), caller(ctx)));
  deliveries.onGet = (const RequestContext ctx, string key) => deliveryRows(tenantOf(ctx),
    [ports.deliveries.get(tenantOf(ctx), DeliveryId(key), caller(ctx))])[0];
  engine.provide("Deliveries", new PortProvider(deliveries));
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

  action("SetActionState", (ctx, p) => one(&actionRows, ctx, ports.actions.setState(tenantOf(ctx),
      ActionId(idParam(p)), idParam(p, "state"), caller(ctx))));
  action("TestAction", (ctx, p) => one(&deliveryRows, ctx, ports.actions.sendTest(tenantOf(ctx),
      ActionId(idParam(p)), caller(ctx))));
  action("SetSubscriptionState", (ctx, p) => one(&subscriptionRows, ctx, ports.subscriptions.setState(tenantOf(ctx),
      SubscriptionId(idParam(p)), idParam(p, "state"), caller(ctx))));
  action("SnoozeSubscription", (ctx, p) => one(&subscriptionRows, ctx, ports.subscriptions.snooze(tenantOf(ctx),
      SubscriptionId(idParam(p)), has(p, "minutes") ? integerOf(p, "minutes") : 0, caller(ctx))));
  action("RetryDelivery", (ctx, p) => one(&deliveryRows, ctx, ports.deliveries.retry(tenantOf(ctx),
      DeliveryId(idParam(p)), caller(ctx))));
  action("PreviewRouting", (ctx, p) => previewRow(ports.events.preview(
      createCommandOf!EventInput(ctx, engine.enforceScopes, p))));
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx))));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
