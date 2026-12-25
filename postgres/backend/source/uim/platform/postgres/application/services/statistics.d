/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.postgres.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.postgres;

mixin(ShowModule!());

@safe:

/// The numeric members of PostgresStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!PostgresStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class PostgresStatisticsService : IPostgresStatisticsService {
  protected PostgresRepositories repos;
  protected IClock clock;
  protected PostgresPolicy policy;

  this(PostgresRepositories repos, IClock clock, PostgresPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  PostgresStatistics compute(TenantId t) {
    PostgresStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    bool[string] backedUp; /// instances with an enabled backup policy
    foreach (b; repos.backupPolicies.findAll(t)) {
      s.backupPolicies++;
      if (b.isEnabled)
        backedUp[b.instanceId.value] = true;
      if (b.status == BackupStatus.failed)
        s.failedBackups++;
      if (b.isOverdue(now))
        s.overdueBackups++;
    }
    foreach (i; repos.instances.findAll(t)) {
      s.instances++;
      s.storageGb += i.storageGb;
      final switch (i.status) {
      case InstanceStatus.active:
        s.activeInstances++;
        s.memoryGb += i.memoryGb;
        if (i.id.value !in backedUp)
          s.unprotectedInstances++;
        break;
      case InstanceStatus.provisioning:
      case InstanceStatus.updating:
        s.provisioningInstances++;
        break;
      case InstanceStatus.stopped:
        s.stoppedInstances++;
        break;
      case InstanceStatus.failed:
        s.failedInstances++;
        break;
      }
    }
    s.plans = repos.plans.countAll(t);
    foreach (b; repos.bindings.findAll(t)) {
      if (b.status.isEnded)
        continue;
      s.bindings++;
      if (b.isActive)
        s.activeBindings++;
      if (b.isExpiring(now))
        s.expiringBindings++;
    }
    s.configurations = repos.configurations.countAll(t);
    foreach (u; repos.databaseUsers.findAll(t)) {
      s.databaseUsers++;
      if (u.status == DatabaseUserStatus.locked)
        s.lockedDatabaseUsers++;
    }
    foreach (x; repos.extensions.findAll(t)) {
      s.extensions++;
      if (x.status == ExtensionStatus.failed)
        s.failedExtensions++;
    }
    foreach (m; repos.maintenanceWindows.findAll(t)) {
      s.maintenanceWindows++;
      if (m.isUpcoming(now))
        s.upcomingMaintenance++;
    }
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        s.instanceQuota = entry.quota.instances;
        s.bindingQuota = entry.quota.bindings;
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
  assert(statisticNames[0] == "instances" && statisticNames.canFind("bindingQuota") && !statisticNames.canFind("tenantId"));
}
