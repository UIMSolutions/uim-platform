/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.snowflake.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.snowflake;

mixin(ShowModule!());

@safe:

/// The numeric members of SnowflakeStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!SnowflakeStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class SnowflakeStatisticsService : ISnowflakeStatisticsService {
  protected SnowflakeRepositories repos;
  protected IClock clock;
  protected SnowflakePolicy policy;

  this(SnowflakeRepositories repos, IClock clock, SnowflakePolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  SnowflakeStatistics compute(TenantId t) {
    SnowflakeStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (a; repos.accounts.findAll(t)) {
      s.accounts++;
      final switch (a.status) {
      case AccountStatus.active:
        s.activeAccounts++;
        break;
      case AccountStatus.pending:
      case AccountStatus.processing:
        s.pendingAccounts++;
        break;
      case AccountStatus.suspended:
      case AccountStatus.inactive:
        s.suspendedAccounts++;
        break;
      case AccountStatus.failed:
        s.failedAccounts++;
        break;
      }
    }
    foreach (c; repos.connectors.findAll(t)) {
      s.connectors++;
      if (c.isActive)
        s.activeConnectors++;
      if (c.status == ConnectorStatus.error_)
        s.connectorErrors++;
    }
    foreach (w; repos.warehouses.findAll(t)) {
      s.warehouses++;
      if (!w.status.isRunning)
        continue;
      s.runningWarehouses++;
      s.creditsPerHour += w.credits;
      if (w.autoSuspend == 0)
        s.alwaysOnWarehouses++;
    }
    foreach (d; repos.databases.findAll(t))
      if (d.isDropped)
        s.droppedDatabases++;
      else
        s.databases++;
    foreach (x; repos.shares.findAll(t)) {
      s.shares++;
      if (x.isActive) {
        s.activeShares++;
        s.sharedTables += x.tableCount;
      }
      if (x.status == ShareStatus.error_)
        s.shareErrors++;
      if (x.isStale(now))
        s.staleShares++;
    }
    s.snowflakeRoles = repos.snowflakeRoles.countAll(t);
    foreach (q; repos.requests.findAll(t)) {
      s.requests++;
      if (!q.status.isFinished)
        s.openRequests++;
      if (q.status == ProvisioningStatus.failed)
        s.failedRequests++;
      if (q.status == ProvisioningStatus.completed && q.completedAt >= since)
        s.completedLast24h++;
    }
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        s.accountQuota = entry.quota.accounts;
        s.warehouseQuota = entry.quota.warehouses;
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
  assert(statisticNames[0] == "accounts" && statisticNames.canFind("warehouseQuota") && !statisticNames.canFind("tenantId"));
}
