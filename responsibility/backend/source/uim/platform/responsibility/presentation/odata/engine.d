/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Binds the EDM model to the driving ports. The resulting engine serves
/// the OData controller, the REST API, the CLI and the GUI. With scope
/// enforcement (HTTP server with authentication) the use cases get the
/// caller's token scopes; otherwise (open mode, CLI, GUI) a trusted caller.
module uim.platform.responsibility.presentation.odata.engine;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// IEntitySetProvider that translates ResponsibilityException.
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
class RspODataEngine : ODataEngine {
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

ODataEngine responsibilityEngine(RspPorts ports, IClock clock, size_t maxPageSize = 0) {
  auto engine = new RspODataEngine(responsibilityModel());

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

  /// Number of entities per value of a key.
  long[string] countBy(E)(E[] items, scope string delegate(const E) @safe key) {
    long[string] n;
    foreach (x; items)
      n[key(x)]++;
    return n;
  }

  // ── row builders with derived facts ─────────────────────────────────────
  Json[] categoryRows(TenantId t, TeamCategory[] items) {
    auto types = countBy!TeamType(ports.teamTypes.list(t, system), (const TeamType x) => x.categoryId.value);
    auto teams = countBy!Team(ports.teams.list(t, system), (const Team x) => x.categoryId.value);
    return items.map!(c => categoryRow(c, types.get(c.id.value, 0), teams.get(c.id.value, 0))).array;
  }

  Json[] teamTypeRows(TenantId t, TeamType[] items) {
    auto categories = namesOf(ports.categories.list(t, system));
    auto teams = countBy!Team(ports.teams.list(t, system), (const Team x) => x.teamTypeId.value);
    return items.map!(x => teamTypeRow(x, categories.get(x.categoryId.value, ""), teams.get(x.id.value, 0))).array;
  }

  Json[] teamRows(TenantId t, Team[] items) {
    auto all = ports.teams.list(t, system);
    Team[string] byId;
    foreach (x; all)
      byId[x.id.value] = x;
    auto types = namesOf(ports.teamTypes.list(t, system));
    auto categories = namesOf(ports.categories.list(t, system));
    auto children = countBy!Team(all, (const Team x) => x.parentTeamId.value);
    auto now = clock.now;
    long[string] members, valid;
    foreach (m; ports.members.list(t, system)) {
      members[m.teamId.value]++;
      if (m.isValidAt(now))
        valid[m.teamId.value]++;
    }
    long[string] usage;
    foreach (r; ports.rules.list(t, system))
      usage[r.teamId.value]++;
    foreach (d; ports.definitions.list(t, system))
      usage[d.teamId.value]++;
    TeamId parentOf(TeamId id) {
      return byId.get(id.value, Team.init).parentTeamId;
    }

    return items.map!((x) {
      TeamFacts f;
      f.teamTypeName = types.get(x.teamTypeId.value, "");
      f.categoryName = categories.get(x.categoryId.value, "");
      f.parentTeamName = byId.get(x.parentTeamId.value, Team.init).name;
      string[] path = [x.name];
      foreach (a; ancestorsOf(x.id, &parentOf, maxHierarchyLevels * 2))
        path = byId.get(a.value, Team.init).name ~ path;
      f.path = path.join(" / ");
      f.members = members.get(x.id.value, 0);
      f.validMembers = valid.get(x.id.value, 0);
      f.children = children.get(x.id.value, 0);
      f.usage = usage.get(x.id.value, 0);
      return teamRow(x, f);
    }).array;
  }

  Json[] memberRows(TenantId t, TeamMember[] items) {
    auto teams = namesOf(ports.teams.list(t, system));
    auto functions = namesOf(ports.functions.list(t, system));
    auto now = clock.now;
    return items.map!(m => memberRow(m, teams.get(m.teamId.value, ""), functions.get(m.functionId.value, ""), now))
      .array;
  }

  Json[] functionRows(TenantId t, MemberFunction[] items) {
    auto members = countBy!TeamMember(ports.members.list(t, system), (const TeamMember m) => m.functionId.value);
    return items.map!(f => functionRow(f, members.get(f.id.value, 0))).array;
  }

  Json[] contextRows(TenantId t, ResponsibilityContext[] items) {
    auto rules = countBy!ResponsibilityRule(ports.rules.list(t, system), (const ResponsibilityRule r) => r.contextId.value);
    auto definitions = countBy!ResponsibilityDefinition(ports.definitions.list(t, system),
      (const ResponsibilityDefinition d) => d.contextId.value);
    auto determinations = countBy!DeterminationLog(ports.determinationLogs.list(t, system),
      (const DeterminationLog l) => l.contextId.value);
    return items.map!(c => contextRow(c, rules.get(c.id.value, 0), definitions.get(c.id.value, 0),
        determinations.get(c.id.value, 0))).array;
  }

  Json[] ruleRows(TenantId t, ResponsibilityRule[] items) {
    auto contexts = namesOf(ports.contexts.list(t, system));
    auto teams = namesOf(ports.teams.list(t, system));
    auto definitions = countBy!ResponsibilityDefinition(ports.definitions.list(t, system),
      (const ResponsibilityDefinition d) => d.ruleId.value);
    return items.map!(r => ruleRow(r, contexts.get(r.contextId.value, ""), teams.get(r.teamId.value, ""),
        definitions.get(r.id.value, 0))).array;
  }

  Json[] definitionRows(TenantId t, ResponsibilityDefinition[] items) {
    auto contexts = namesOf(ports.contexts.list(t, system));
    auto rules = namesOf(ports.rules.list(t, system));
    auto teams = namesOf(ports.teams.list(t, system));
    auto now = clock.now;
    return items.map!(d => definitionRow(d, contexts.get(d.contextId.value, ""), rules.get(d.ruleId.value, ""),
        teams.get(d.teamId.value, ""), now)).array;
  }

  Json[] determinationRows(TenantId t, DeterminationLog[] items, bool simulated = false) {
    auto contexts = namesOf(ports.contexts.list(t, system));
    auto rules = namesOf(ports.rules.list(t, system));
    auto definitions = namesOf(ports.definitions.list(t, system));
    auto teams = namesOf(ports.teams.list(t, system));
    auto language = currentLanguage;
    return items.map!(l => determinationRow(l, DeterminationNames(contexts.get(l.contextId.value, ""),
        rules.get(l.ruleId.value, ""), definitions.get(l.definitionId.value, ""), teams.get(l.teamId.value, "")),
        simulated, language)).array;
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
  engine.provide("Categories", resourceProvider(
      cast(IManageResource!(TeamCategory, TeamCategoryId, CategoryInput)) ports.categories, &categoryRows));
  engine.provide("TeamTypes", resourceProvider(
      cast(IManageResource!(TeamType, TeamTypeId, TeamTypeInput)) ports.teamTypes, &teamTypeRows));
  engine.provide("Teams", resourceProvider(cast(IManageResource!(Team, TeamId, TeamInput)) ports.teams, &teamRows));
  engine.provide("Members", resourceProvider(
      cast(IManageResource!(TeamMember, TeamMemberId, MemberInput)) ports.members, &memberRows));
  engine.provide("Functions", resourceProvider(
      cast(IManageResource!(MemberFunction, MemberFunctionId, FunctionInput)) ports.functions, &functionRows));
  engine.provide("Contexts", resourceProvider(cast(IManageResource!(ResponsibilityContext, ResponsibilityContextId,
      ContextInput)) ports.contexts, &contextRows));
  engine.provide("Rules", resourceProvider(cast(IManageResource!(ResponsibilityRule, ResponsibilityRuleId,
      RuleInput)) ports.rules, &ruleRows));
  engine.provide("Definitions", resourceProvider(cast(IManageResource!(ResponsibilityDefinition,
      ResponsibilityDefinitionId, DefinitionInput)) ports.definitions, &definitionRows));
  engine.provide("Roles", resourceProvider(cast(IManageResource!(Role, RoleId, RoleInput)) ports.roles, &roleRows));

  auto determinations = new DelegateEntitySetProvider;
  determinations.onList = (const RequestContext ctx) => determinationRows(tenantOf(ctx),
    ports.determinationLogs.list(tenantOf(ctx), caller(ctx)));
  determinations.onGet = (const RequestContext ctx, string key) => determinationRows(tenantOf(ctx), [
    ports.determinationLogs.get(tenantOf(ctx), DeterminationLogId(key), caller(ctx))
  ])[0];
  determinations.onRemove = (const RequestContext ctx, string key) {
    ports.determinationLogs.remove(tenantOf(ctx), DeterminationLogId(key), caller(ctx));
  };
  engine.provide("DeterminationLogs", new PortProvider(determinations));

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

  Json determine(const RequestContext ctx, Json p, bool simulate) {
    auto r = determineRequest(ctx, engine.enforceScopes, p, simulate);
    return determinationRows(tenantOf(ctx), [ports.determination.determine(r)], simulate)[0];
  }

  action("SetTeamStatus", (ctx, p) => one(&teamRows, ctx, ports.teams.setStatus(tenantOf(ctx), TeamId(idParam(p)),
      idParam(p, "status"), caller(ctx))));
  action("SetRuleStatus", (ctx, p) => one(&ruleRows, ctx, ports.rules.setStatus(tenantOf(ctx),
      ResponsibilityRuleId(idParam(p)), idParam(p, "status"), caller(ctx))));
  action("DetermineAgents", (ctx, p) => determine(ctx, p, false));
  action("SimulateDetermination", (ctx, p) => determine(ctx, p, true));
  action("PurgeDeterminationLogs", (ctx, p) => resultRow(ports.determinationLogs.purge(tenantOf(ctx), caller(ctx))));
  action("RunHousekeeping", (ctx, p) => resultRow(ports.housekeeping.run(tenantOf(ctx), actorOf(ctx))));
  action("UnlockUser", (ctx, p) => userRowOf(tenantOf(ctx), ports.users.unlockUser(tenantOf(ctx),
      UserAccountId(idParam(p)), actorOf(ctx))));
  action("PurgeLogs", (ctx, p) => resultRow(ports.auditLog.purge(tenantOf(ctx), actorOf(ctx))));
  action("SeedDemoData", (ctx, p) => resultRow(seedDemoData(ports, tenantOf(ctx), actorOf(ctx))));

  engine.maxPageSize = maxPageSize;
  engine.verify();
  return engine;
}
