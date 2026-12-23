/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API and the CLI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI) a trusted caller.
module uim.platform.datasphere_composer.presentation.odata.engine;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates ComposerException.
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
class ComposerODataEngine : ODataEngine {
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

ODataEngine composerEngine(ComposerPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new ComposerODataEngine(composerModel());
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

  string[string] namesOf(E)(E[] items) {
    string[string] names;
    foreach (e; items)
      names[e.id.value] = e.name;
    return names;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] providerRows(const RequestContext ctx, DataProvider[] items) {
    long[string] products;
    foreach (p; ports.products.list(tenantOf(ctx), system))
      products[p.providerId.value]++;
    return items.map!(p => providerRow(p, products.get(p.id.value, 0))).array;
  }

  Json[] productRows(const RequestContext ctx, DataProduct[] items) {
    auto t = tenantOf(ctx);
    auto providers = namesOf(ports.providers.list(t, system));
    auto records = ports.records.countsByProduct(t);
    string[string] configs;
    foreach (c; ports.configs.list(t, system))
      configs[c.dataProductId.value] = c.id.value;
    return items.map!(p => productRow(p, providers.get(p.providerId.value, ""), records.get(p.id.value, 0),
      configs.get(p.id.value, ""))).array;
  }

  Json[] configRows(const RequestContext ctx, DataSourceConfig[] items) {
    auto t = tenantOf(ctx);
    auto products = namesOf(ports.products.list(t, system));
    long[string] mappings;
    foreach (m; ports.mappings.list(t, system))
      mappings[m.configId.value]++;
    return items.map!(c => configRow(c, products.get(c.dataProductId.value, ""), mappings.get(c.id.value, 0))).array;
  }

  Json runRowOf(CompositionRun r) {
    return runRow(r, currentLanguage());
  }

  Json[] tenantRows(const RequestContext ctx, TenantEntry[] items) {
    return items.map!((e) {
      auto tenant = TenantId(e.id.value);
      return tenantRow(e, TenantUsage(ports.products.list(tenant, system).length,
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
  engine.provide("Providers", resourceProvider(cast(IManageResource!(DataProvider, DataProviderId, ProviderInput)) ports.providers,
      &providerRows));
  engine.provide("Products", resourceProvider(cast(IManageResource!(DataProduct, DataProductId, ProductInput)) ports.products,
      &productRows));
  engine.provide("Rules", resourceProvider(cast(IManageResource!(UnificationRule, UnificationRuleId, RuleInput)) ports.rules,
      (const RequestContext ctx, UnificationRule[] items) => items.map!(r => ruleRow(r)).array));
  engine.provide("Configs", resourceProvider(cast(IManageResource!(DataSourceConfig, DataSourceConfigId, ConfigInput)) ports.configs,
      &configRows));
  engine.provide("Mappings", resourceProvider(cast(IManageResource!(AttributeMapping, AttributeMappingId, MappingInput)) ports.mappings,
      (const RequestContext ctx, AttributeMapping[] items) => items.map!(m => mappingRow(m)).array));
  engine.provide("Records", resourceProvider(cast(IManageResource!(SourceRecord, SourceRecordId, RecordInput)) ports.records,
      (const RequestContext ctx, SourceRecord[] items) => items.map!(r => recordRow(r)).array));
  engine.provide("Tenants", resourceProvider(
      cast(IManageResource!(TenantEntry, TenantEntryId, TenantInput)) ports.tenants, &tenantRows));
  engine.provide("Roles", resourceProvider(cast(IManageResource!(Role, RoleId, RoleInput)) ports.roles, &roleRows));

  auto runs = new DelegateEntitySetProvider;
  runs.onList = (const RequestContext ctx) => ports.compose.list(tenantOf(ctx), caller(ctx)).map!(r => runRowOf(r)).array;
  runs.onGet = (const RequestContext ctx, string key) => runRowOf(ports.compose.get(tenantOf(ctx), CompositionRunId(key),
      caller(ctx)));
  runs.onRemove = (const RequestContext ctx, string key) {
    ports.compose.remove(tenantOf(ctx), CompositionRunId(key), caller(ctx));
  };
  engine.provide("Runs", new PortProvider(runs));

  auto profiles = new DelegateEntitySetProvider;
  profiles.onList = (const RequestContext ctx) => ports.profiles.list(tenantOf(ctx), caller(ctx)).map!(p => profileRow(p)).array;
  profiles.onGet = (const RequestContext ctx, string key) => profileRow(ports.profiles.get(tenantOf(ctx),
      CustomerProfileId(key), caller(ctx)));
  profiles.onRemove = (const RequestContext ctx, string key) {
    ports.profiles.remove(tenantOf(ctx), CustomerProfileId(key), caller(ctx));
  };
  engine.provide("Profiles", new PortProvider(profiles));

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

  action("CheckComposition", (ctx, p) => checkRow(ports.compose.check(tenantOf(ctx), listOf(p, "dataProductIds"),
      caller(ctx)), currentLanguage()));
  action("StartRun", (ctx, p) => runRowOf(ports.compose.start(runRequestOf(ctx, engine.enforceScopes, p))));
  action("IngestRecords", (ctx, p) => resultJson(ports.records.ingest(ingestRequestOf(ctx, engine.enforceScopes, p))));
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx), clock.now)));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
