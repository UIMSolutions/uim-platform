/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.situation_automation.ports.services.statistics;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

struct SituationAutomationStatistics {
  TenantId tenantId;
  long templates;
  long activeTemplates;
  long draftTemplates;
  long inactiveTemplates;
  long situations;
  long openSituations; /// open, in progress or escalated
  long inProgressSituations;
  long escalatedSituations;
  long overdueSituations;
  long criticalSituations; /// not closed, severity critical
  long unassignedSituations; /// not closed, nobody assigned
  long resolvedSituations;
  long dismissedSituations;
  long autoResolvedSituations;
  long automationPercent; /// resolved automatically of all resolved
  long situationsLast24h;
  long resolvedLast24h;
  long avgResolutionHours; /// detection → resolution of the resolved ones
  long actions;
  long activeActions;
  long rules;
  long activeRules;
  long ruleExecutions;
  long templateQuota; /// 0 = unlimited
  long ruleQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and operation entries of the audit log
  long logEntriesLast24h;
  long logWarningsLast24h;
}

interface ISituationAutomationStatisticsService {
  SituationAutomationStatistics compute(TenantId t);
}
