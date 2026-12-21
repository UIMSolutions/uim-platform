/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API and the CLI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI) a trusted caller.
module uim.platform.event_mesh.presentation.odata.engine;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates EventMeshException.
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
class EventMeshODataEngine : ODataEngine {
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

ODataEngine eventMeshEngine(EventMeshPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new EventMeshODataEngine(eventMeshModel());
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

  // ── row builders with derived facts ─────────────────────────────────────
  MeshNames namesOf(TenantId t) {
    string[string] map(T)(T[] items) {
      string[string] names;
      foreach (e; items)
        names[e.id.value] = e.name;
      return names;
    }

    return MeshNames(map(ports.brokers.list(t, system)), map(ports.queues.list(t, system)),
      map(ports.topics.list(t, system)), map(ports.subscriptions.list(t, system)), map(ports.schemas.list(t, system)),
      map(ports.applications.list(t, system)));
  }

  /// How many of the items refer to an id.
  static long[string] tally(alias reference, T)(T[] items) {
    long[string] n;
    foreach (e; items)
      n[reference(e)]++;
    return n;
  }

  Json[] brokerRows(TenantId t, BrokerService[] items) {
    auto allQueues = ports.queues.list(t, system);
    auto queues = tally!(e => e.brokerServiceId.value)(allQueues);
    auto topics = tally!(e => e.brokerServiceId.value)(ports.topics.list(t, system));
    auto subscriptions = tally!(e => e.brokerServiceId.value)(ports.subscriptions.list(t, system));
    auto applications = tally!(e => e.brokerServiceId.value)(ports.applications.list(t, system));
    auto loads = ports.queues.loads(t);
    long[string] open;
    foreach (q; allQueues)
      if (auto load = q.id.value in loads)
        open[q.brokerServiceId.value] += load.depth;
    return items.map!((b) {
      auto j = entityRow(b);
      auto id = b.id.value;
      j["queues"] = queues.get(id, 0);
      j["topics"] = topics.get(id, 0);
      j["subscriptions"] = subscriptions.get(id, 0);
      j["applications"] = applications.get(id, 0);
      j["openMessages"] = open.get(id, 0);
      return j;
    }).array;
  }

  Json[] queueRows(TenantId t, EventQueue[] items) {
    auto names = namesOf(t);
    auto loads = ports.queues.loads(t);
    auto subscriptions = tally!(e => e.queueId.value)(ports.subscriptions.list(t, system));
    return items.map!(q => queueRow(q, names, loads.get(q.id.value, QueueLoad.init), subscriptions.get(q.id.value, 0))).array;
  }

  Json[] topicRows(TenantId t, Topic[] items) {
    auto names = namesOf(t);
    auto subscriptions = tally!(e => e.topicId.value)(ports.subscriptions.list(t, system));
    return items.map!(e => topicRow(e, names, subscriptions.get(e.id.value, 0))).array;
  }

  Json[] subscriptionRows(TenantId t, EventSubscription[] items) {
    auto names = namesOf(t);
    return items.map!(e => subscriptionRow(e, names)).array;
  }

  Json[] messageRows(TenantId t, EventMessage[] items) {
    auto names = namesOf(t);
    return items.map!(e => messageRow(e, names, currentLanguage())).array;
  }

  Json[] schemaRows(TenantId t, EventSchema[] items) {
    auto topics = tally!(e => e.schemaId.value)(ports.topics.list(t, system));
    return items.map!((e) {
      auto j = entityRow(e);
      j["topics"] = topics.get(e.id.value, 0);
      return j;
    }).array;
  }

  Json[] applicationRows(TenantId t, EventApplication[] items) {
    auto names = namesOf(t);
    auto subscriptions = tally!(e => e.applicationId.value)(ports.subscriptions.list(t, system));
    return items.map!(e => applicationRow(e, names, subscriptions.get(e.id.value, 0))).array;
  }

  Json[] bridgeRows(TenantId t, MeshBridge[] items) {
    auto names = namesOf(t);
    return items.map!(e => bridgeRow(e, names)).array;
  }

  Json[] tenantRows(TenantId t, TenantEntry[] items) {
    return items.map!((e) {
      auto tenant = TenantId(e.id.value);
      return tenantRow(e, TenantUsage(ports.brokers.list(tenant, system).length,
        ports.queues.list(tenant, system).length, ports.users.listUsers(tenant).length));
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
  engine.provide("BrokerServices", resourceProvider(
      cast(IManageResource!(BrokerService, BrokerServiceId, BrokerServiceInput)) ports.brokers, &brokerRows));
  engine.provide("Queues", resourceProvider(
      cast(IManageResource!(EventQueue, EventQueueId, QueueInput)) ports.queues, &queueRows));
  engine.provide("Topics", resourceProvider(cast(IManageResource!(Topic, TopicId, TopicInput)) ports.topics, &topicRows));
  engine.provide("Subscriptions", resourceProvider(
      cast(IManageResource!(EventSubscription, EventSubscriptionId, SubscriptionInput)) ports.subscriptions,
      &subscriptionRows));
  engine.provide("EventSchemas", resourceProvider(
      cast(IManageResource!(EventSchema, EventSchemaId, SchemaInput)) ports.schemas, &schemaRows));
  engine.provide("EventApplications", resourceProvider(
      cast(IManageResource!(EventApplication, EventApplicationId, ApplicationInput)) ports.applications,
      &applicationRows));
  engine.provide("MeshBridges", resourceProvider(
      cast(IManageResource!(MeshBridge, MeshBridgeId, BridgeInput)) ports.bridges, &bridgeRows));
  engine.provide("Tenants", resourceProvider(
      cast(IManageResource!(TenantEntry, TenantEntryId, TenantInput)) ports.tenants, &tenantRows));
  engine.provide("Roles", resourceProvider(cast(IManageResource!(Role, RoleId, RoleInput)) ports.roles, &roleRows));

  auto messages = new DelegateEntitySetProvider;
  messages.onList = (const RequestContext ctx) => messageRows(tenantOf(ctx), ports.messages.list(tenantOf(ctx), caller(ctx)));
  messages.onGet = (const RequestContext ctx, string key) => messageRows(tenantOf(ctx), [
    ports.messages.get(tenantOf(ctx), EventMessageId(key), caller(ctx))
  ])[0];
  messages.onRemove = (const RequestContext ctx, string key) {
    ports.messages.remove(tenantOf(ctx), EventMessageId(key), caller(ctx));
  };
  engine.provide("EventMessages", new PortProvider(messages));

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

  action("PublishMessage", (ctx, p) => resultJson(ports.messages.publish(publishRequestOf(ctx, engine.enforceScopes, p))));
  action("ReceiveMessage", (ctx, p) {
    auto r = receiveRequestOf(ctx, engine.enforceScopes, p);
    auto m = ports.messages.receive(r);
    if (m.isNull)
      throw new EventMeshException(EventMeshErrorKind.notFound, "rule.noMessage",
        [r.queueId.length ? r.queueId : r.subscriptionId]);
    return messageRows(tenantOf(ctx), [m])[0];
  });
  action("AcknowledgeMessage", (ctx, p) => messageRows(tenantOf(ctx), [
      ports.messages.acknowledge(tenantOf(ctx), EventMessageId(idParam(p)), caller(ctx))
    ])[0]);
  action("RejectMessage", (ctx, p) => messageRows(tenantOf(ctx), [
      ports.messages.reject(tenantOf(ctx), EventMessageId(idParam(p)), caller(ctx))
    ])[0]);
  action("PurgeQueue", (ctx, p) => resultJson(ports.queues.purge(tenantOf(ctx), EventQueueId(idParam(p)), caller(ctx))));
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx))));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
