/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.situation_automation.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// The numeric members of SituationAutomationStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!SituationAutomationStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class SituationAutomationStatisticsService : ISituationAutomationStatisticsService {
  protected SituationAutomationRepositories repos;
  protected IClock clock;
  protected SituationAutomationPolicy policy;

  this(SituationAutomationRepositories repos, IClock clock, SituationAutomationPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  SituationAutomationStatistics compute(TenantId t) {
    SituationAutomationStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (tpl; repos.templates.findAll(t)) {
      s.templates++;
      final switch (tpl.status) {
      case TemplateStatus.active:
        s.activeTemplates++;
        break;
      case TemplateStatus.draft:
        s.draftTemplates++;
        break;
      case TemplateStatus.inactive:
        s.inactiveTemplates++;
        break;
      }
    }
    long resolutionHnsecs;
    foreach (x; repos.situations.findAll(t)) {
      s.situations++;
      if (x.detectedAt >= since)
        s.situationsLast24h++;
      if (!x.isClosed) {
        s.openSituations++;
        if (x.status == SituationStatus.inProgress)
          s.inProgressSituations++;
        if (x.status == SituationStatus.escalated)
          s.escalatedSituations++;
        if (x.isOverdue(now))
          s.overdueSituations++;
        if (x.severity == SituationSeverity.critical)
          s.criticalSituations++;
        if (x.assignedTo.length == 0)
          s.unassignedSituations++;
        continue;
      }
      if (x.status == SituationStatus.dismissed) {
        s.dismissedSituations++;
        continue;
      }
      s.resolvedSituations++;
      if (x.resolution == ResolutionType.automatic)
        s.autoResolvedSituations++;
      if (x.resolvedAt >= since)
        s.resolvedLast24h++;
      if (x.resolvedAt > x.detectedAt && x.detectedAt > 0)
        resolutionHnsecs += x.resolvedAt - x.detectedAt;
    }
    if (s.resolvedSituations > 0) {
      s.automationPercent = s.autoResolvedSituations * 100 / s.resolvedSituations;
      s.avgResolutionHours = resolutionHnsecs / s.resolvedSituations / (3600 * hnsecsPerSecondL);
    }
    foreach (a; repos.actions.findAll(t)) {
      s.actions++;
      if (a.isActive)
        s.activeActions++;
    }
    foreach (r; repos.rules.findAll(t)) {
      s.rules++;
      if (r.isActive)
        s.activeRules++;
      s.ruleExecutions += r.executions;
    }
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        s.templateQuota = entry.quota.templates;
        s.ruleQuota = entry.quota.rules;
      }
    } else
      foreach (e; repos.tenants.findAll(provider)) {
        s.tenants++;
        if (!e.isActive)
          s.suspendedTenants++;
      }
    auto users = repos.users.findAll(t);
    s.users = users.length;
    s.lockedUsers = users.count!(u => u.isLockedAt(now));
    s.roles = repos.roles.countAll(t);
    foreach (e; repos.logs.findSince(t, since))
      if (e.category == LogCategory.configuration || e.category == LogCategory.operation)
        s.changesLast24h++;
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.logWarningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames[0] == "templates" && statisticNames.canFind("ruleQuota") && !statisticNames.canFind("tenantId"));
}
