/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.responsibility.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

/// The numeric members of RspStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!RspStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class RspStatisticsService : IRspStatisticsService {
  protected RspRepositories repos;
  protected IClock clock;

  this(RspRepositories repos, IClock clock) {
    this.repos = repos;
    this.clock = clock;
  }

  RspStatistics compute(TenantId t) {
    RspStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    s.categories = repos.categories.countAll(t);
    s.teamTypes = repos.teamTypes.countAll(t);
    foreach (team; repos.teams.findAll(t)) {
      s.teams++;
      if (team.isActive)
        s.activeTeams++;
    }
    foreach (m; repos.members.findAll(t)) {
      s.members++;
      if (m.isValidAt(now))
        s.validMembers++;
    }
    s.functions = repos.functions.countAll(t);
    foreach (c; repos.contexts.findAll(t)) {
      s.contexts++;
      if (c.isActive)
        s.activeContexts++;
    }
    foreach (r; repos.rules.findAll(t)) {
      s.rules++;
      if (r.isActive)
        s.activeRules++;
    }
    foreach (d; repos.definitions.findAll(t)) {
      s.definitions++;
      if (d.status == DefinitionStatus.active && d.isValidAt(now))
        s.activeDefinitions++;
    }
    s.determinationsLast24h = repos.determinations.countSince(t, since);
    s.failedDeterminationsLast24h = repos.determinations.countSince(t, since, true);
    auto users = repos.users.findAll(t);
    s.users = users.length;
    s.lockedUsers = users.count!(u => u.isLockedAt(now));
    s.roles = repos.roles.countAll(t);
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.warningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 20 && statisticNames[0] == "categories");
}
