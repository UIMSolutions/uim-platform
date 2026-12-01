/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.ui_flexibility.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

/// The numeric members of FlxStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!FlxStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class FlxStatisticsService : IFlxStatisticsService {
  protected FlxRepositories repos;
  protected IClock clock;

  this(FlxRepositories repos, IClock clock) {
    this.repos = repos;
    this.clock = clock;
  }

  FlxStatistics compute(TenantId t) {
    FlxStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto apps = repos.applications.findAll(t);
    s.applications = apps.length;
    s.activeApplications = apps.count!(a => a.isServedAt(now));
    auto versions = repos.versions.findAll(t);
    s.versions = versions.count!(v => !v.isDraft);
    bool[string] draftIds;
    foreach (v; versions)
      if (v.isDraft)
        draftIds[v.id.value] = true;
    s.drafts = draftIds.length;
    foreach (c; repos.changes.findAll(t)) {
      s.changes++;
      if (isDeliveredLayer(c.layer))
        s.deliveredChanges++;
      else if (c.layer == FlexLayer.customer) {
        s.customerChanges++;
        if (c.versionId.value in draftIds)
          s.draftChanges++;
      } else
        s.userChanges++;
    }
    auto variants = repos.variants.findAll(t);
    s.variants = variants.length;
    s.publicVariants = variants.count!(v => v.visibility == FlexVisibility.public_);
    auto personal = repos.personalizations.findAll(t);
    s.personalizations = personal.length;
    bool[string] people;
    foreach (p; personal)
      people[p.userId] = true;
    s.personalizedUsers = people.length;
    auto users = repos.users.findAll(t);
    s.users = users.length;
    s.lockedUsers = users.count!(u => u.isLockedAt(now));
    s.roles = repos.roles.countAll(t);
    auto since = plusDays(now, -1);
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.warningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 18 && statisticNames[0] == "applications");
}
