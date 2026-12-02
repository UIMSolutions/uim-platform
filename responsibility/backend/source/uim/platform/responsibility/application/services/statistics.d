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
    foreach (w; repos.workspaces.findAll(t)) {
      s.workspaces++;
      if (w.isRunning)
        s.runningWorkspaces++;
    }
    foreach (c; repos.clusters.findAll(t)) {
      s.clusters++;
      if (c.state == ClusterState.running)
        s.runningClusters++;
      s.activeWorkers += c.activeWorkers;
    }
    foreach (w; repos.warehouses.findAll(t)) {
      s.warehouses++;
      if (w.state == WarehouseState.running)
        s.runningWarehouses++;
    }
    s.notebooks = repos.notebooks.countAll(t);
    foreach (j; repos.jobs.findAll(t)) {
      s.jobs++;
      if (j.isScheduled)
        s.scheduledJobs++;
      if (j.status == JobStatus.paused)
        s.pausedJobs++;
    }
    foreach (r; repos.runs.findAll(t)) {
      s.runs++;
      if (r.isActive)
        s.activeRuns++;
      if (r.endedAt >= since) {
        if (r.state == RunState.succeeded)
          s.succeededRunsLast24h++;
        else if (r.state == RunState.failed || r.state == RunState.timedOut)
          s.failedRunsLast24h++;
      }
    }
    s.tables = repos.tables.countAll(t);
    foreach (d; repos.dataProducts.findAll(t)) {
      s.dataProducts++;
      if (d.status == DataProductStatus.available)
        s.availableDataProducts++;
    }
    s.experiments = repos.experiments.countAll(t);
    foreach (m; repos.models.findAll(t)) {
      s.models++;
      if (m.stage == ModelStage.production)
        s.productionModels++;
    }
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
  assert(statisticNames.length == 26 && statisticNames[0] == "workspaces");
}
