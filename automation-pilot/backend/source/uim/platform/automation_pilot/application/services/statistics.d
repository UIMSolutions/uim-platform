/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.automation_pilot.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// The numeric members of AplStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!AplStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class AplStatisticsService : IAplStatisticsService {
  protected AplRepositories repos;
  protected IClock clock;
  protected AplPolicy policy;

  this(AplRepositories repos, IClock clock, AplPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  AplStatistics compute(TenantId t) {
    AplStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    auto month = plusDays(now, -30);
    foreach (p; repos.projects.findAll(t)) {
      s.projects++;
      if (p.isActive)
        s.activeProjects++;
      else
        s.archivedProjects++;
    }
    s.templates = repos.templates.countAll(t);
    foreach (d; repos.devSpaces.findAll(t)) {
      s.devSpaces++;
      if (d.isRunning)
        s.runningDevSpaces++;
    }
    foreach (p; repos.pipelines.findAll(t)) {
      s.pipelines++;
      if (p.active)
        s.activePipelines++;
    }
    long finished, succeeded, buildSeconds;
    foreach (j; repos.jobs.findAll(t)) {
      s.buildJobs++;
      if (j.isRunning)
        s.runningJobs++;
      if (j.startedAt >= since) {
        s.jobsLast24h++;
        if (j.status == JobStatus.failed)
          s.failedJobsLast24h++;
      }
      if (j.finishedAt >= month && (j.status == JobStatus.succeeded || j.status == JobStatus.failed)) {
        finished++;
        if (j.status == JobStatus.succeeded) {
          succeeded++;
          buildSeconds += j.durationMsAt(now) / 1000;
        }
      }
    }
    s.successRatePercent = finished ? succeeded * 100 / finished : 0;
    s.meanBuildSeconds = succeeded ? buildSeconds / succeeded : 0;
    foreach (d; repos.deployments.findAll(t)) {
      s.deployments++;
      if (d.isActive) {
        s.activeDeployments++;
        if (isProduction(d.landscape))
          s.productionDeployments++;
      }
      if (d.isPending)
        s.pendingDeployments++;
      if (d.status == DeploymentStatus.rolledBack)
        s.rollbacks++;
    }
    s.bindings = repos.bindings.countAll(t);
    foreach (g; repos.generations.findAll(t)) {
      s.generations++;
      if (g.createdAt.toStdTime >= since)
        s.generationsLast24h++;
      if (g.status == GenerationStatus.applied)
        s.appliedGenerations++;
    }
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        auto q = entry.quota;
        s.projectQuota = q.projects;
        s.devSpaceQuota = q.devSpaces;
        s.generationQuota = q.generationsPerDay;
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
    s.warningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 34 && statisticNames[0] == "projects");
}
