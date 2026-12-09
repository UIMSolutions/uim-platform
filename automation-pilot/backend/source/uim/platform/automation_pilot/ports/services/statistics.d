/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.automation_pilot.ports.services.statistics;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

struct AplStatistics {
  TenantId tenantId;
  long projects;
  long activeProjects;
  long archivedProjects;
  long templates;
  long devSpaces;
  long runningDevSpaces;
  long pipelines;
  long activePipelines;
  long buildJobs;
  long runningJobs;
  long jobsLast24h;
  long failedJobsLast24h;
  long successRatePercent; /// finished jobs of the last 30 days
  long meanBuildSeconds; /// succeeded jobs of the last 30 days
  long deployments;
  long activeDeployments;
  long productionDeployments; /// active in production
  long pendingDeployments;
  long rollbacks;
  long bindings;
  long generations;
  long generationsLast24h;
  long appliedGenerations;
  long projectQuota; /// 0 = unlimited
  long devSpaceQuota;
  long generationQuota; /// per day
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and operation entries of the audit log
  long logEntriesLast24h;
  long warningsLast24h;
}

interface IAplStatisticsService {
  AplStatistics compute(TenantId t);
}
