/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Agent determination — the core of the service, free of storage:
///
///  1. Definitions of the context that apply to the object (active, valid
///     at the time, scope matching the object's "region" / "site"
///     attribute), the most specific scope first (site, regional, global),
///     then by priority. A definition applies its rule (if active) with its
///     team and functions; a definition without rule takes the members of
///     its team.
///  2. Then the active rules of the context that no active definition
///     binds, by priority. (A rule used by a definition only applies where
///     that definition applies — e.g. a rule of the EMEA definition.)
///  3. The first step that yields agents decides.
///
/// Rule types:
///   directAssignment  the listed agents
///   teamBased         valid members of the active team with one of the roles
///                     (default: responsible, accountable) and functions
///   businessRule      only if the expression matches the attributes; then
///                     like teamBased (or the listed agents without team)
///   hierarchical      like teamBased; without agents the parent teams are
///                     tried, up to maxLevels levels (escalation)
module uim.platform.responsibility.domain.services.determination;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// Read access to the organization (implemented by the use case, cached per call).
interface ITeamDirectory {
  /// The team, or Team.init (isNull).
  Team team(TeamId id);
  /// All members of the team (valid or not).
  TeamMember[] members(TeamId id);
}

/// What is determined.
struct DeterminationQuery {
  Json attributes; /// the business object (flat JSON object)
  long at; /// time of validity checks (std time)
  string[] roles; /// RACI roles of the agents ([] = those of the rule)
}

/// A determined agent.
struct Agent {
  string userId;
  string displayName;
  string email;
  MemberRole role = MemberRole.responsible;
  string functionId;
  string teamId;

  /// "user|displayName|email|role|function|team" (stored in the log).
  string toDetail() const {
    return [userId, displayName, email, cast(string) role, functionId, teamId].join("|");
  }

  static Agent fromDetail(string detail) {
    auto parts = detail.split("|");
    while (parts.length < 6)
      parts ~= "";
    Agent a;
    a.userId = parts[0];
    a.displayName = parts[1];
    a.email = parts[2];
    a.role = domainEnumOr!MemberRole(parts[3], MemberRole.responsible);
    a.functionId = parts[4];
    a.teamId = parts[5];
    return a;
  }
}

/// The outcome of a determination.
struct DeterminationOutcome {
  DeterminationStatus status = DeterminationStatus.noAgentFound;
  Agent[] agents;
  ResponsibilityRuleId ruleId;
  ResponsibilityDefinitionId definitionId;
  TeamId teamId;
  int evaluatedRules;
  string messageKey;
  string[] messageArgs;
}

/// One evaluation step (a definition, a rule, or both).
private struct Step {
  ResponsibilityRule rule; /// isNull: the team of the definition
  ResponsibilityDefinition definition; /// isNull: a plain rule
  TeamId team;
  string[] functions;
}

DeterminationOutcome determineAgents(const ResponsibilityContext context, ResponsibilityRule[] rules,
  ResponsibilityDefinition[] definitions, ITeamDirectory directory, DeterminationQuery query) {
  ResponsibilityRule[string] ruleById;
  foreach (r; rules)
    if (r.contextId == context.id)
      ruleById[r.id.value] = r;

  // 1. matching definitions, most specific first
  auto applying = definitions.filter!(d => d.contextId == context.id && d.appliesTo(query.attributes, query.at))
    .array;
  applying.sort!((a, b) => a.specificity != b.specificity ? a.specificity > b.specificity
      : a.priority != b.priority ? a.priority < b.priority : a.createdAt < b.createdAt);
  Step[] steps;
  foreach (d; applying) {
    Step s;
    s.definition = d;
    if (!d.ruleId.isNull) {
      auto r = d.ruleId.value in ruleById;
      if (r is null || !r.isActive)
        continue; // the rule of the definition is switched off
      s.rule = *r;
    }
    s.team = !d.teamId.isNull ? d.teamId : s.rule.teamId;
    s.functions = d.functionIds.length ? d.functionIds.dup : s.rule.functionIds.dup;
    steps ~= s;
  }

  // 2. active rules no active definition binds, by priority
  bool[string] bound;
  foreach (d; definitions)
    if (d.contextId == context.id && d.status == DefinitionStatus.active && !d.ruleId.isNull)
      bound[d.ruleId.value] = true;
  auto plain = ruleById.values.filter!(r => r.isActive && r.id.value !in bound).array;
  plain.sort!((a, b) => a.priority != b.priority ? a.priority < b.priority : a.createdAt < b.createdAt);
  foreach (r; plain)
    steps ~= Step(r, ResponsibilityDefinition.init, r.teamId, r.functionIds.dup);

  DeterminationOutcome outcome;
  if (steps.length == 0) {
    outcome.messageKey = "det.noRules";
    outcome.messageArgs = [context.id.value];
    return outcome;
  }

  // 3. the first step with agents decides
  foreach (s; steps) {
    outcome.evaluatedRules++;
    TeamId from;
    auto agents = evaluate(s, directory, query, from);
    if (agents.length == 0)
      continue;
    outcome.status = DeterminationStatus.success;
    outcome.agents = agents;
    outcome.ruleId = s.rule.id;
    outcome.definitionId = s.definition.id;
    outcome.teamId = from;
    if (!s.rule.isNull) {
      outcome.messageKey = "det.found";
      outcome.messageArgs = [agents.length.to!string, s.rule.name];
    } else {
      outcome.messageKey = "det.foundTeam";
      outcome.messageArgs = [agents.length.to!string, directory.team(from).name];
    }
    return outcome;
  }
  outcome.messageKey = "det.noAgents";
  outcome.messageArgs = [outcome.evaluatedRules.to!string];
  return outcome;
}

/// The agents of one step; `from` is the team they came from.
private Agent[] evaluate(Step s, ITeamDirectory directory, DeterminationQuery query, out TeamId from) {
  auto roles = query.roles.length ? query.roles.map!(r => domainEnumOr!MemberRole(r, MemberRole.responsible)).array
    : s.rule.isNull ? defaultAgentRoles.dup : s.rule.agentRoles;
  if (s.rule.isNull) {
    from = s.team;
    return teamAgents(s.team, roles, s.functions, directory, query.at);
  }
  final switch (s.rule.ruleType) {
  case RuleType.directAssignment:
    return listedAgents(s.rule.agents);
  case RuleType.businessRule:
    if (!parseExpression(s.rule.expression).matches(query.attributes))
      return null;
    if (s.team.isNull)
      return listedAgents(s.rule.agents);
    from = s.team;
    return teamAgents(s.team, roles, s.functions, directory, query.at);
  case RuleType.teamBased:
    from = s.team;
    return teamAgents(s.team, roles, s.functions, directory, query.at);
  case RuleType.hierarchical:
    from = s.team;
    auto agents = teamAgents(s.team, roles, s.functions, directory, query.at);
    if (agents.length)
      return agents;
    foreach (parent; ancestorsOf(s.team, (TeamId t) => directory.team(t).parentTeamId, s.rule.maxLevels)) {
      agents = teamAgents(parent, roles, s.functions, directory, query.at);
      if (agents.length) {
        from = parent;
        return agents;
      }
    }
    return null;
  }
}

private Agent[] listedAgents(const string[] users) {
  Agent[] agents;
  foreach (u; users)
    if (!agents.canFind!(a => a.userId == u))
      agents ~= Agent(u);
  return agents;
}

/// Members of an active team, valid at the time, with one of the roles and
/// (if functions are given) one of the functions; one entry per user.
private Agent[] teamAgents(TeamId teamId, const MemberRole[] roles, const string[] functions, ITeamDirectory directory,
  long at) {
  if (teamId.isNull)
    return null;
  auto team = directory.team(teamId);
  if (team.isNull || !team.isActive)
    return null;
  Agent[] agents;
  foreach (m; directory.members(teamId)) {
    if (!m.isValidAt(at) || !roles.canFind(m.role))
      continue;
    if (functions.length && !functions.canFind(m.functionId.value))
      continue;
    if (agents.canFind!(a => a.userId == m.userId))
      continue;
    agents ~= Agent(m.userId, m.displayName, m.email, m.role, m.functionId.value, teamId.value);
  }
  return agents;
}

version (unittest) {
  private class TestDirectory : ITeamDirectory {
    Team[string] teams;
    TeamMember[][string] byTeam;

    void add(string id, string parent = "", TeamStatus status = TeamStatus.active) {
      Team t;
      t.id = TeamId(id);
      t.name = id.toUpper;
      t.parentTeamId = TeamId(parent);
      t.status = status;
      teams[id] = t;
    }

    void member(string team, string user, MemberRole role = MemberRole.responsible, string function_ = "",
      long from = 0, long to = 0) {
      TeamMember m;
      m.id = TeamMemberId(team ~ "-" ~ user);
      m.teamId = TeamId(team);
      m.userId = user;
      m.role = role;
      m.functionId = MemberFunctionId(function_);
      m.validFrom = from;
      m.validTo = to;
      byTeam[team] ~= m;
    }

    Team team(TeamId id) {
      return teams.get(id.value, Team.init);
    }

    TeamMember[] members(TeamId id) {
      return byTeam.get(id.value, null);
    }
  }

  private ResponsibilityRule rule(string id, RuleType type, int priority, string team = "", string[] agents = null,
    string expression = "") {
    ResponsibilityRule r;
    r.id = ResponsibilityRuleId(id);
    r.contextId = ResponsibilityContextId("po");
    r.name = id;
    r.ruleType = type;
    r.priority = priority;
    r.teamId = TeamId(team);
    r.agents = agents;
    r.expression = expression;
    return r;
  }
}

///
unittest {
  ResponsibilityContext po;
  po.id = ResponsibilityContextId("po");
  auto dir = new TestDirectory;
  dir.add("finance");
  dir.add("ap", "finance");
  dir.add("ap-emea", "ap");
  dir.add("old", "", TeamStatus.archived);
  dir.member("finance", "cfo", MemberRole.accountable);
  dir.member("ap", "ada");
  dir.member("ap", "bob", MemberRole.informed);
  dir.member("ap", "eve", MemberRole.responsible, "approver", 0, 50);
  dir.member("old", "zed");
  auto q = DeterminationQuery(Json(["amount": Json(25_000), "region": Json("EMEA")]), 10);

  // no rules
  auto none = determineAgents(po, [], [], dir, q);
  assert(none.status == DeterminationStatus.noAgentFound && none.messageKey == "det.noRules");

  // team based: responsible / accountable members valid now
  auto team = determineAgents(po, [rule("team", RuleType.teamBased, 10, "ap")], [], dir, q);
  assert(team.status == DeterminationStatus.success && team.agents.map!(a => a.userId).array == ["ada", "eve"]);
  assert(team.teamId == TeamId("ap") && team.ruleId == ResponsibilityRuleId("team") && team.messageKey == "det.found");
  // validity: eve's membership ended
  q.at = 60;
  assert(determineAgents(po, [rule("team", RuleType.teamBased, 10, "ap")], [], dir, q).agents.length == 1);
  // roles of the request
  q.roles = ["informed"];
  assert(determineAgents(po, [rule("team", RuleType.teamBased, 10, "ap")], [], dir, q).agents[0].userId == "bob");
  q.roles = null;
  q.at = 10;

  // priority: the business rule first, falls through when it does not match
  auto big = rule("big", RuleType.businessRule, 1, "", ["cfo"], "amount > 100000");
  auto direct = rule("direct", RuleType.directAssignment, 50, "", ["dave", "dave"]);
  auto r = determineAgents(po, [direct, big], [], dir, q);
  assert(r.ruleId == ResponsibilityRuleId("direct") && r.agents.length == 1 && r.evaluatedRules == 2);
  q.attributes["amount"] = 500_000;
  assert(determineAgents(po, [direct, big], [], dir, q).agents[0].userId == "cfo");
  q.attributes["amount"] = 25_000;

  // hierarchical escalation: ap-emea has nobody → ap
  auto h = determineAgents(po, [rule("esc", RuleType.hierarchical, 10, "ap-emea")], [], dir, q);
  assert(h.status == DeterminationStatus.success && h.teamId == TeamId("ap") && h.agents.length == 2);
  auto limited = rule("esc", RuleType.hierarchical, 10, "ap-emea");
  limited.maxLevels = 0;
  assert(determineAgents(po, [limited], [], dir, q).status == DeterminationStatus.noAgentFound);
  // archived teams yield nobody
  assert(determineAgents(po, [rule("old", RuleType.teamBased, 10, "old")], [], dir, q).messageKey == "det.noAgents");

  // definitions: the regional one beats the global one and binds its rule
  ResponsibilityDefinition global, emea;
  global.id = ResponsibilityDefinitionId("global");
  global.contextId = po.id;
  global.teamId = TeamId("finance");
  emea = global;
  emea.id = ResponsibilityDefinitionId("emea");
  emea.scope_ = AssignmentScope.regional;
  emea.scopeValue = "emea";
  emea.ruleId = ResponsibilityRuleId("team");
  emea.teamId = TeamId.init;
  auto rules = [rule("team", RuleType.teamBased, 10, "ap"), direct];
  auto d = determineAgents(po, rules, [global, emea], dir, q);
  assert(d.definitionId == ResponsibilityDefinitionId("emea") && d.teamId == TeamId("ap"));
  q.attributes["region"] = "APJ"; // only the global definition applies, the bound rule "team" does not
  auto g = determineAgents(po, rules, [global, emea], dir, q);
  assert(g.definitionId == ResponsibilityDefinitionId("global") && g.agents[0].userId == "cfo" && g.messageKey == "det.foundTeam");
  global.status = DefinitionStatus.inactive;
  auto p = determineAgents(po, rules, [global, emea], dir, q);
  assert(p.ruleId == ResponsibilityRuleId("direct") && p.definitionId.isNull);

  auto a = Agent("ada", "Ada", "ada@example.com", MemberRole.accountable, "approver", "ap");
  assert(Agent.fromDetail(a.toDetail) == a && Agent.fromDetail("x").userId == "x");
}
