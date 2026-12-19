/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API, the CLI and the GUI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI, GUI) a trusted caller.
module uim.platform.integration_suite.presentation.odata.engine;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates IntegrationSuiteException.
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
class IsuODataEngine : ODataEngine {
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

ODataEngine integrationSuiteEngine(IsuPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new IsuODataEngine(integrationSuiteModel());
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

  Json[] packageRows(TenantId t, IntegrationPackage[] items) {
    long[string] flows, deployed, mappings;
    foreach (f; ports.flows.list(t, system)) {
      flows[f.packageId]++;
      if (f.isStarted)
        deployed[f.packageId]++;
    }
    foreach (m; ports.mappings.list(t, system))
      mappings[m.packageId]++;
    return items.map!(p => packageRow(p, flows.get(p.id.value, 0), deployed.get(p.id.value, 0),
        mappings.get(p.id.value, 0))).array;
  }

  Json[] flowRows(TenantId t, IntegrationFlow[] items) {
    auto packages = namesOf(ports.packages.list(t, system));
    auto mappings = namesOf(ports.mappings.list(t, system));
    FlowUsage[string] usage;
    foreach (m; ports.messages.list(t, system)) {
      auto u = m.flowId in usage;
      if (u is null) {
        usage[m.flowId] = FlowUsage.init;
        u = m.flowId in usage;
      }
      u.messages++;
      if (needsAttention(m.status))
        u.failedMessages++;
      u.lastMessageAt = max(u.lastMessageAt, m.processedAt);
    }
    return items.map!((f) {
      auto u = usage.get(f.id.value, FlowUsage.init);
      u.packageName = packages.get(f.packageId, "");
      u.mappingName = mappings.get(f.mappingId, "");
      return flowRow(f, u);
    }).array;
  }

  Json[] mappingRows(TenantId t, MessageMapping[] items) {
    auto packages = namesOf(ports.packages.list(t, system));
    long[string] flows;
    foreach (f; ports.flows.list(t, system))
      if (f.mappingId.length)
        flows[f.mappingId]++;
    return items.map!(m => mappingRow(m, packages.get(m.packageId, ""), flows.get(m.id.value, 0))).array;
  }

  Json[] messageRows(TenantId t, MessageLog[] items) {
    string[string] names, packages;
    foreach (f; ports.flows.list(t, system)) {
      names[f.id.value] = f.name;
      packages[f.id.value] = f.packageId;
    }
    return items.map!(m => messageRow(m, names.get(m.flowId, ""), packages.get(m.flowId, ""))).array;
  }

  Json[] apiProxyRows(TenantId t, ApiProxy[] items) {
    long[string] products;
    foreach (p; ports.apiProducts.list(t, system))
      foreach (id; p.apiProxyIds)
        products[id]++;
    return items.map!(a => apiProxyRow(a, products.get(a.id.value, 0))).array;
  }

  Json[] apiProductRows(TenantId t, ApiProduct[] items) {
    return items.map!(p => apiProductRow(p)).array;
  }

  Json[] queueRows(TenantId t, MessageQueue[] items) {
    long[string] subscriptions;
    foreach (x; ports.subscriptions.list(t, system))
      subscriptions[x.queueId]++;
    return items.map!(q => queueRow(q, subscriptions.get(q.id.value, 0))).array;
  }

  Json[] subscriptionRows(TenantId t, TopicSubscription[] items) {
    auto queues = namesOf(ports.queues.list(t, system));
    return items.map!(x => subscriptionRow(x, queues.get(x.queueId, ""))).array;
  }

  Json[] partnerRows(TenantId t, TradingPartner[] items) {
    return items.map!(p => partnerRow(p)).array;
  }

  Json[] webhookRows(TenantId t, Webhook[] items) {
    return items.map!(x => webhookRow(x)).array;
  }

  Json[] accountRows(TenantId t, ServiceAccount[] items) {
    auto at = clock.now;
    return items.map!(a => accountRow(a, at)).array;
  }

  Json[] tenantRows(TenantId t, TenantEntry[] items) {
    auto since = plusDays(nowStdTime(), -1);
    return items.map!((e) {
      auto tenant = TenantId(e.id.value);
      return tenantRow(e, TenantUsage(ports.flows.list(tenant, system).length,
        ports.messages.list(tenant, system).count!(x => x.processedAt >= since),
        ports.apiProxies.list(tenant, system).length, ports.users.listUsers(tenant).length));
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
  engine.provide("IntegrationPackages", resourceProvider(
      cast(IManageResource!(IntegrationPackage, IntegrationPackageId, PackageInput)) ports.packages, &packageRows));
  engine.provide("IntegrationFlows", resourceProvider(
      cast(IManageResource!(IntegrationFlow, IntegrationFlowId, FlowInput)) ports.flows, &flowRows));
  engine.provide("MessageMappings", resourceProvider(
      cast(IManageResource!(MessageMapping, MessageMappingId, MappingInput)) ports.mappings, &mappingRows));
  engine.provide("ApiProxies", resourceProvider(
      cast(IManageResource!(ApiProxy, ApiProxyId, ApiProxyInput)) ports.apiProxies, &apiProxyRows));
  engine.provide("ApiProducts", resourceProvider(
      cast(IManageResource!(ApiProduct, ApiProductId, ApiProductInput)) ports.apiProducts, &apiProductRows));
  engine.provide("MessageQueues", resourceProvider(
      cast(IManageResource!(MessageQueue, MessageQueueId, QueueInput)) ports.queues, &queueRows));
  engine.provide("TopicSubscriptions", resourceProvider(
      cast(IManageResource!(TopicSubscription, TopicSubscriptionId, SubscriptionInput)) ports.subscriptions,
      &subscriptionRows));
  engine.provide("TradingPartners", resourceProvider(
      cast(IManageResource!(TradingPartner, TradingPartnerId, PartnerInput)) ports.partners, &partnerRows));
  engine.provide("Webhooks", resourceProvider(
      cast(IManageResource!(Webhook, WebhookId, WebhookInput)) ports.webhooks, &webhookRows));
  // service accounts: the secret is created with the account and shown once
  auto accounts = new DelegateEntitySetProvider;
  accounts.onList = (const RequestContext ctx) => accountRows(tenantOf(ctx), ports.accounts.list(tenantOf(ctx),
      caller(ctx)));
  accounts.onGet = (const RequestContext ctx, string key) => accountRows(tenantOf(ctx), [
    ports.accounts.get(tenantOf(ctx), ServiceAccountId(key), caller(ctx))
  ])[0];
  accounts.onCreate = (const RequestContext ctx, Json payload) {
    auto t = tenantOf(ctx);
    auto a = ports.accounts.create(createCommandOf!AccountInput(ctx, engine.enforceScopes, payload));
    auto secret = ports.accounts.rotateSecret(t, a.id, caller(ctx));
    return accountRow(ports.accounts.get(t, a.id, caller(ctx)), clock.now, secret);
  };
  accounts.onUpdate = (const RequestContext ctx, string key, Json payload) => accountRows(tenantOf(ctx), [
    ports.accounts.update(updateCommandOf!AccountInput(ctx, engine.enforceScopes, key, payload))
  ])[0];
  accounts.onRemove = (const RequestContext ctx, string key) {
    ports.accounts.remove(tenantOf(ctx), ServiceAccountId(key), caller(ctx));
  };
  engine.provide("ServiceAccounts", new PortProvider(accounts));
  engine.provide("Tenants", resourceProvider(
      cast(IManageResource!(TenantEntry, TenantEntryId, TenantInput)) ports.tenants, &tenantRows));
  engine.provide("Roles", resourceProvider(cast(IManageResource!(Role, RoleId, RoleInput)) ports.roles, &roleRows));

  auto messages = new DelegateEntitySetProvider;
  messages.onList = (const RequestContext ctx) => messageRows(tenantOf(ctx), ports.messages.list(tenantOf(ctx),
      caller(ctx)));
  messages.onGet = (const RequestContext ctx, string key) => messageRows(tenantOf(ctx), [
    ports.messages.get(tenantOf(ctx), MessageLogId(key), caller(ctx))
  ])[0];
  messages.onRemove = (const RequestContext ctx, string key) {
    ports.messages.remove(tenantOf(ctx), MessageLogId(key), caller(ctx));
  };
  engine.provide("MessageLogs", new PortProvider(messages));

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

  action("DeployFlow", (ctx, p) => one(&flowRows, ctx, ports.flows.deploy(tenantOf(ctx),
      IntegrationFlowId(idParam(p)), caller(ctx))));
  action("UndeployFlow", (ctx, p) => one(&flowRows, ctx, ports.flows.undeploy(tenantOf(ctx),
      IntegrationFlowId(idParam(p)), caller(ctx))));
  action("SendMessage", (ctx, p) {
    SendMessageCommand c;
    c.tenantId = tenantOf(ctx);
    c.caller = caller(ctx);
    c.flowId = idParam(p, "flowId");
    c.payload = textOrJsonOf(p, "payload");
    c.sender = textOf(p, "sender");
    c.correlationId = textOf(p, "correlationId");
    c.channel = textOf(p, "channel").length ? textOf(p, "channel") : "ui";
    return one(&messageRows, ctx, ports.flows.send(c));
  });
  action("RetryMessage", (ctx, p) => one(&messageRows, ctx, ports.messages.retry(tenantOf(ctx),
      MessageLogId(idParam(p)), caller(ctx))));
  action("CancelMessage", (ctx, p) => one(&messageRows, ctx, ports.messages.cancel(tenantOf(ctx),
      MessageLogId(idParam(p)), caller(ctx))));
  action("PublishEvent", (ctx, p) {
    PublishEventCommand c;
    c.tenantId = tenantOf(ctx);
    c.caller = caller(ctx);
    c.topic = idParam(p, "topic");
    c.payload = textOrJsonOf(p, "payload");
    return resultJson(ports.queues.publish(c));
  });
  action("PurgeQueue", (ctx, p) => one(&queueRows, ctx, ports.queues.purge(tenantOf(ctx),
      MessageQueueId(idParam(p)), caller(ctx))));
  action("TestWebhook", (ctx, p) => webhookRow(ports.webhooks.test(tenantOf(ctx), WebhookId(idParam(p)),
      caller(ctx))));
  action("RotateSecret", (ctx, p) {
    auto t = tenantOf(ctx);
    auto id = ServiceAccountId(idParam(p));
    auto secret = ports.accounts.rotateSecret(t, id, caller(ctx));
    return accountRow(ports.accounts.get(t, id, caller(ctx)), clock.now, secret);
  });
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx), clock.now)));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
