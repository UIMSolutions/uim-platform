/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API and the CLI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI) a trusted caller.
module uim.platform.situation_automation.presentation.odata.engine;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates SituationAutomationException.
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
class SituationAutomationODataEngine : ODataEngine {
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

ODataEngine situationAutomationEngine(SituationAutomationPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new SituationAutomationODataEngine(situationAutomationModel());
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

  /// id → name of templates and actions, for the rows of situations and rules.
  string[string] templateNames(TenantId t) {
    string[string] names;
    foreach (e; ports.templates.list(t, system))
      names[e.id.value] = e.name;
    return names;
  }

  string[string] actionNames(TenantId t) {
    string[string] names;
    foreach (e; ports.actions.list(t, system))
      names[e.id.value] = e.name;
    return names;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] templateRows(const RequestContext ctx, SituationTemplate[] items) {
    auto t = tenantOf(ctx);
    TemplateFacts[string] facts;
    foreach (x; ports.situations.list(t, system)) {
      auto f = facts.get(x.situationTemplateId.value, TemplateFacts.init);
      f.situations++;
      if (!x.isClosed)
        f.openSituations++;
      else if (x.status == SituationStatus.resolved) {
        f.resolved++;
        if (x.resolution == ResolutionType.automatic)
          f.autoResolved++;
      }
      facts[x.situationTemplateId.value] = f;
    }
    foreach (r; ports.rules.list(t, system)) {
      auto f = facts.get(r.situationTemplateId.value, TemplateFacts.init);
      f.rules++;
      facts[r.situationTemplateId.value] = f;
    }
    return items.map!(e => templateRow(e, facts.get(e.id.value, TemplateFacts.init))).array;
  }

  Json[] situationRows(const RequestContext ctx, Situation[] items) {
    auto t = tenantOf(ctx);
    auto templates = templateNames(t);
    auto actions = actionNames(t);
    string[string] rules;
    foreach (r; ports.rules.list(t, system))
      rules[r.id.value] = r.name;
    auto at = clock.now;
    return items.map!(e => situationRow(e, SituationNames(templates.get(e.situationTemplateId.value, ""),
      actions.get(e.actionId.value, ""), rules.get(e.ruleId.value, "")), at)).array;
  }

  Json[] actionRows(const RequestContext ctx, SituationAction[] items) {
    long[string] rules, executions;
    foreach (r; ports.rules.list(tenantOf(ctx), system)) {
      rules[r.actionId.value]++;
      executions[r.actionId.value] += r.executions;
    }
    return items.map!(e => actionRow(e, rules.get(e.id.value, 0), executions.get(e.id.value, 0))).array;
  }

  Json[] ruleRows(const RequestContext ctx, AutomationRule[] items) {
    auto t = tenantOf(ctx);
    auto templates = templateNames(t);
    auto actions = actionNames(t);
    return items.map!(e => ruleRow(e, templates.get(e.situationTemplateId.value, ""), actions.get(e.actionId.value, ""))).array;
  }

  Json templateRowOf(const RequestContext ctx, SituationTemplate e) {
    return templateRows(ctx, [e])[0];
  }

  Json situationRowOf(const RequestContext ctx, Situation e) {
    return situationRows(ctx, [e])[0];
  }

  Json[] tenantRows(const RequestContext ctx, TenantEntry[] items) {
    return items.map!((e) {
      auto tenant = TenantId(e.id.value);
      return tenantRow(e, TenantUsage(ports.templates.list(tenant, system).length,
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
  engine.provide("SituationTemplates", resourceProvider(cast(IManageResource!(SituationTemplate, SituationTemplateId,
      TemplateInput)) ports.templates, &templateRows));
  engine.provide("Situations", resourceProvider(cast(IManageResource!(Situation, SituationId,
      SituationInput)) ports.situations, &situationRows));
  engine.provide("SituationActions", resourceProvider(cast(IManageResource!(SituationAction, SituationActionId,
      ActionInput)) ports.actions, &actionRows));
  engine.provide("AutomationRules", resourceProvider(cast(IManageResource!(AutomationRule, AutomationRuleId,
      RuleInput)) ports.rules, &ruleRows));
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

  action("ActivateTemplate", (ctx, p) => templateRowOf(ctx, ports.templates.activate(tenantOf(ctx),
      SituationTemplateId(idParam(p)), caller(ctx))));
  action("DeactivateTemplate", (ctx, p) => templateRowOf(ctx, ports.templates.deactivate(tenantOf(ctx),
      SituationTemplateId(idParam(p)), caller(ctx))));
  action("AssignSituation", (ctx, p) => situationRowOf(ctx, ports.situations.assign(tenantOf(ctx),
      SituationId(idParam(p)), textOf(p, "user"), caller(ctx))));
  action("ResolveSituation", (ctx, p) => situationRowOf(ctx, ports.situations.resolve(resolveRequestOf(ctx,
      engine.enforceScopes, p))));
  action("DismissSituation", (ctx, p) => situationRowOf(ctx, ports.situations.dismiss(tenantOf(ctx),
      SituationId(idParam(p)), textOf(p, "message"), caller(ctx))));
  action("EscalateSituation", (ctx, p) => situationRowOf(ctx, ports.situations.escalate(tenantOf(ctx),
      SituationId(idParam(p)), textOf(p, "message"), caller(ctx))));
  action("SetSituationStatus", (ctx, p) => situationRowOf(ctx, ports.situations.changeStatus(tenantOf(ctx),
      SituationId(idParam(p)), idParam(p, "status"), textOf(p, "message"), caller(ctx))));
  action("ApplyRules", (ctx, p) => situationRowOf(ctx, ports.situations.applyRules(tenantOf(ctx),
      SituationId(idParam(p)), caller(ctx))));
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx), clock.now)));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
