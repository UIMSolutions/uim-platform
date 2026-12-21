/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.abap_compiler.ports.services.statistics;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

struct AbapStatistics {
  TenantId tenantId;
  long programs;
  long reports;
  long classPools;
  long otherPrograms;
  long sourceLines;
  long compiledPrograms; /// last compilation succeeded
  long failedPrograms; /// last compilation failed
  long notCompiledPrograms;
  long jobs;
  long jobsLast24h;
  long failedJobsLast24h;
  long errorsLast24h;
  long warningsLast24h;
  long successRatePercent; /// of the jobs of the last 24 hours
  long programQuota; /// 0 = unlimited
  long compilationQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// development and operation entries of the audit log
  long logEntriesLast24h;
  long logWarningsLast24h;
}

interface IAbapStatisticsService {
  AbapStatistics compute(TenantId t);
}
