/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API, the CLI and the GUI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI, GUI) a trusted caller.
module uim.platform.customer_identity.presentation.odata.engine;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates CustomerIdentityException.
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
class CidODataEngine : ODataEngine {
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
    return translated!Json(() => super.create(ctx, setName, definitionTexts(setName, payload)));
  }

  override Json update(const RequestContext ctx, string setName, string key, Json payload) {
    return translated!Json(() => super.update(ctx, setName, key, definitionTexts(setName, payload)));
  }

  /// The definition of a command may be sent as JSON arrays (REST clients)
  /// or as their text (the UI): the model declares the text.
  static Json definitionTexts(string setName, Json payload) @trusted {
    if (setName != "Commands" || payload.type != Json.Type.object)
      return payload;
    auto p = payload.clone;
    foreach (k; ["parameters", "steps", "outputs"])
      if (k in p && (p[k].type == Json.Type.array || p[k].type == Json.Type.object))
        p[k] = p[k].toString;
    return p;
  }

  override void remove(const RequestContext ctx, string setName, string key) {
    translated!void(() { super.remove(ctx, setName, key); });
  }

  override Json invoke(const RequestContext ctx, string actionName, Json parameters) {
    return translated!Json(() => super.invoke(ctx, actionName, parameters));
  }
}

ODataEngine customerIdentityEngine(CidPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new CidODataEngine(customerIdentityModel());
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

  string[string] commandNames(TenantId t) {
    return namesOf(ports.commands.list(t, system));
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] catalogRows(TenantId t, Catalog[] items) {
    long[string] commands;
    foreach (c; ports.commands.list(t, system))
      commands[c.catalogId]++;
    return items.map!(c => catalogRow(c, commands.get(c.id.value, 0))).array;
  }

  Json[] commandRows(TenantId t, Command[] items) {
    auto catalogs = namesOf(ports.catalogs.list(t, system));
    CommandFacts[string] facts;
    foreach (c; items)
      facts[c.id.value] = CommandFacts(catalogs.get(c.catalogId, ""));
    foreach (e; ports.executions.list(t, system))
      if (auto f = e.commandId.value in facts) {
        f.executions++;
        if (f.last.isNull || e.startedAt > f.last.startedAt)
          f.last = e;
      }
    return items.map!(c => commandRow(c, facts[c.id.value])).array;
  }

  Json[] inputSetRows(TenantId t, InputSet[] items) {
    auto commands = commandNames(t);
    return items.map!(x => inputSetRow(x, commands.get(x.commandId, ""))).array;
  }

  Json[] executionRows(TenantId t, Execution[] items) {
    auto commands = commandNames(t);
    auto at = clock.now;
    return items.map!(e => executionRow(e, commands.get(e.commandId.value, ""), at)).array;
  }

  Json[] scheduleRows(TenantId t, Schedule[] items) {
    auto commands = commandNames(t);
    return items.map!(x => scheduleRow(x, commands.get(x.commandId, ""))).array;
  }

  Json[] triggerRows(TenantId t, Trigger[] items) {
    auto commands = commandNames(t);
    return items.map!(x => triggerRow(x, commands.get(x.commandId, ""))).array;
  }

  Json[] accountRows(TenantId t, ServiceAccount[] items) {
    auto at = clock.now;
    return items.map!(a => accountRow(a, at)).array;
  }

  Json[] tenantRows(TenantId t, TenantEntry[] items) {
    return items.map!((e) {
      auto tenant = TenantId(e.id.value);
      return tenantRow(e, TenantUsage(ports.commands.list(tenant, system).count!(c => !c.builtIn),
        ports.executions.list(tenant, system).length, ports.users.listUsers(tenant).length));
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
  engine.provide("Catalogs", resourceProvider(
      cast(IManageResource!(Catalog, CatalogId, CatalogInput)) ports.catalogs, &catalogRows));
  engine.provide("Commands", resourceProvider(
      cast(IManageResource!(Command, CommandId, CommandInput)) ports.commands, &commandRows));
  engine.provide("InputSets", resourceProvider(
      cast(IManageResource!(InputSet, InputSetId, InputSetInput)) ports.inputSets, &inputSetRows));
  engine.provide("Schedules", resourceProvider(
      cast(IManageResource!(Schedule, ScheduleId, ScheduleInput)) ports.schedules, &scheduleRows));
  engine.provide("Triggers", resourceProvider(
      cast(IManageResource!(Trigger, TriggerId, TriggerInput)) ports.triggers, &triggerRows));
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

  auto executions = new DelegateEntitySetProvider;
  executions.onList = (const RequestContext ctx) => executionRows(tenantOf(ctx), ports.executions.list(tenantOf(ctx),
      caller(ctx)));
  executions.onGet = (const RequestContext ctx, string key) => executionRows(tenantOf(ctx), [
    ports.executions.get(tenantOf(ctx), ExecutionId(key), caller(ctx))
  ])[0];
  executions.onRemove = (const RequestContext ctx, string key) {
    ports.executions.remove(tenantOf(ctx), ExecutionId(key), caller(ctx));
  };
  engine.provide("Executions", new PortProvider(executions));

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

  action("ExecuteCommand", (ctx, p) {
    ExecuteCommand c;
    c.tenantId = tenantOf(ctx);
    c.caller = caller(ctx);
    c.commandId = idParam(p, "commandId");
    c.inputSetId = textOf(p, "inputSetId");
    c.input = inputLines(p, "input");
    c.note = textOf(p, "note");
    return one(&executionRows, ctx, ports.executions.execute(c));
  });
  action("DecideExecution", (ctx, p) => one(&executionRows, ctx, ports.executions.decide(tenantOf(ctx),
      ExecutionId(idParam(p)), idParam(p, "decision"), textOf(p, "note"), caller(ctx))));
  action("CancelExecution", (ctx, p) => one(&executionRows, ctx, ports.executions.cancel(tenantOf(ctx),
      ExecutionId(idParam(p)), textOf(p, "note"), caller(ctx))));
  action("RetryExecution", (ctx, p) => one(&executionRows, ctx, ports.executions.retry(tenantOf(ctx),
      ExecutionId(idParam(p)), caller(ctx))));
  action("PublishEvent", (ctx, p) {
    auto started = ports.executions.publish(tenantOf(ctx), AutomationEvent(idParam(p, "eventType"), textOf(p,
      "source"), eventData(p, "data")), caller(ctx));
    return Json([
      "executions": Json(started.length), "executionIds": Json(started.map!(e => e.id.value).join(","))
    ]);
  });
  action("CopyCommand", (ctx, p) => one(&commandRows, ctx, ports.commands.copy(tenantOf(ctx), CommandId(idParam(p)),
      textOf(p, "newId"), textOf(p, "catalogId"), caller(ctx))));
  action("ExportCatalog", (ctx, p) => Json(["content": Json(ports.catalogs.exportCatalog(tenantOf(ctx),
      CatalogId(idParam(p)), caller(ctx)).toPrettyString)]));
  action("ImportCatalog", (ctx, p) => one(&catalogRows, ctx, ports.catalogs.importCatalog(tenantOf(ctx),
      contentOf(p, "content"), caller(ctx))));
  action("PauseSchedule", (ctx, p) => one(&scheduleRows, ctx, ports.schedules.pause(tenantOf(ctx),
      ScheduleId(idParam(p)), caller(ctx))));
  action("ResumeSchedule", (ctx, p) => one(&scheduleRows, ctx, ports.schedules.resume(tenantOf(ctx),
      ScheduleId(idParam(p)), caller(ctx))));
  action("RotateSecret", (ctx, p) {
    auto t = tenantOf(ctx);
    auto id = ServiceAccountId(idParam(p));
    auto secret = ports.accounts.rotateSecret(t, id, caller(ctx));
    return accountRow(ports.accounts.get(t, id, caller(ctx)), clock.now, secret);
  });
  action("LoadBuiltInCatalog", (ctx, p) => Json(["commands": Json(ports.catalogs.loadBuiltIn(tenantOf(ctx),
      caller(ctx)))]));
  action("RunHousekeeping", (ctx, p) => resultJson(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultJson(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultJson(seedDemoData(ports, tenantOf(ctx), actorOf(ctx), clock.now)));
  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
