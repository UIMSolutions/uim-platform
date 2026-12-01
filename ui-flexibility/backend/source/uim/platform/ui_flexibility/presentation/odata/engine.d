/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API, the CLI and the GUI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI, GUI) a trusted caller.
module uim.platform.ui_flexibility.presentation.odata.engine;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates FlexibilityException.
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
class FlxODataEngine : ODataEngine {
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

ODataEngine flexibilityEngine(FlxPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new FlxODataEngine(flexibilityModel());

  Caller caller(const RequestContext ctx) {
    return callerOf(ctx, engine.enforceScopes);
  }

  /// A provider over a maintained resource port; rows(t, caller, entities)
  /// builds the rows of many entities at once (derived facts once per call).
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

  string[string] applicationNames(TenantId t) {
    string[string] n;
    foreach (a; ports.applications.list(t, system))
      n[a.id.value] = a.name;
    return n;
  }

  VersionFacts[string] versionFacts(TenantId t) {
    VersionFacts[string] f;
    foreach (v; ports.versions.list(t, system))
      f[v.id.value] = VersionFacts(cast(string) v.status, v.versionNumber);
    return f;
  }

  long[string] countBy(alias key, R)(R items) {
    long[string] n;
    foreach (x; items)
      n[key(x)]++;
    return n;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] applicationRows(TenantId t, FlexApplication[] items) {
    auto now = clock.now;
    auto changes = countBy!(c => c.applicationId.value)(ports.changes.list(t, system));
    auto variants = countBy!(v => v.applicationId.value)(ports.variants.list(t, system));
    auto personal = countBy!(p => p.applicationId.value)(ports.personalizations.list(t, system));
    ApplicationFacts[string] facts;
    foreach (v; ports.versions.list(t, system)) {
      auto f = facts.get(v.applicationId.value, ApplicationFacts.init);
      if (v.isActive) {
        f.activeVersionId = v.id.value;
        f.activeVersionNumber = v.versionNumber;
      } else if (v.isDraft)
        f.draftVersionId = v.id.value;
      if (!v.isDraft)
        f.versions++;
      facts[v.applicationId.value] = f;
    }
    return items.map!((a) {
      auto k = a.id.value;
      auto f = facts.get(k, ApplicationFacts.init);
      f.served = a.isServedAt(now);
      f.changes = changes.get(k, 0);
      f.variants = variants.get(k, 0);
      f.personalizations = personal.get(k, 0);
      return applicationRow(a, f);
    }).array;
  }

  Json[] changeRows(TenantId t, FlexChange[] items) {
    auto names = applicationNames(t);
    auto versions = versionFacts(t);
    return items.map!(c => changeRow(c, names.get(c.applicationId.value, ""), versions.get(c.versionId.value,
        VersionFacts.init))).array;
  }

  Json[] variantRows(TenantId t, FlexVariant[] items) {
    auto names = applicationNames(t);
    auto versions = versionFacts(t);
    return items.map!(v => variantRow(v, names.get(v.applicationId.value, ""), versions.get(v.versionId.value,
        VersionFacts.init))).array;
  }

  Json[] versionRows(TenantId t, FlexVersion[] items) {
    auto names = applicationNames(t);
    auto changes = countBy!(c => c.versionId.value)(ports.changes.list(t, system).filter!(c => c.isVersioned));
    auto variants = countBy!(v => v.versionId.value)(ports.variants.list(t, system).filter!(v => v.isVersioned));
    return items.map!(v => versionRow(v, names.get(v.applicationId.value, ""), changes.get(v.id.value, 0),
        variants.get(v.id.value, 0))).array;
  }

  Json[] personalizationRows(TenantId t, FlexPersonalization[] items) {
    auto names = applicationNames(t);
    return items.map!(p => personalizationRow(p, names.get(p.applicationId.value, ""))).array;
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
  engine.provide("Applications", resourceProvider(
      cast(IManageResource!(FlexApplication, FlexApplicationId, ApplicationInput)) ports.applications, &applicationRows));
  engine.provide("Changes", resourceProvider(
      cast(IManageResource!(FlexChange, FlexChangeId, ChangeInput)) ports.changes, &changeRows));
  engine.provide("Variants", resourceProvider(
      cast(IManageResource!(FlexVariant, FlexVariantId, VariantInput)) ports.variants, &variantRows));
  engine.provide("Versions", resourceProvider(
      cast(IManageResource!(FlexVersion, FlexVersionId, VersionInput)) ports.versions, &versionRows));
  engine.provide("Personalizations", resourceProvider(
      cast(IManageResource!(FlexPersonalization, FlexPersonalizationId, PersonalizationInput)) ports.personalizations,
      &personalizationRows));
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

  action("OpenDraft", (ctx, p) => versionRows(tenantOf(ctx), [
      ports.versions.draftOf(tenantOf(ctx), FlexApplicationId(idParam(p, "applicationId")), caller(ctx), true)
    ])[0]);
  action("DiscardDraft", (ctx, p) => resultRow(ports.versions.discardDraft(tenantOf(ctx),
      FlexApplicationId(idParam(p, "applicationId")), caller(ctx))));
  action("ActivateVersion", (ctx, p) => versionRows(tenantOf(ctx), [
      ports.versions.activate(tenantOf(ctx), FlexVersionId(idParam(p)), caller(ctx), textOf(p, "title"))
    ])[0]);
  action("ResetPersonalization", (ctx, p) => resultRow(ports.personalizations.reset(tenantOf(ctx),
      FlexApplicationId(idParam(p, "applicationId")), textOf(p, "userId"), caller(ctx))));
  action("LoadFlexData", (ctx, p) => flexDataRow(ports.flexData.load(tenantOf(ctx),
      FlexApplicationId(idParam(p, "applicationId")), caller(ctx), boolOf(p, "draft"))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultRow(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultRow(seedDemoData(ports, tenantOf(ctx), actorOf(ctx))));

  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
