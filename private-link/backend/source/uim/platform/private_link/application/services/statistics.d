/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.private_link.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.private_link;

mixin(ShowModule!());

@safe:

/// The numeric members of PrivateLinkStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!PrivateLinkStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class PrivateLinkStatisticsService : IPrivateLinkStatisticsService {
  protected PrivateLinkRepositories repos;
  protected IClock clock;
  protected PrivateLinkPolicy policy;

  this(PrivateLinkRepositories repos, IClock clock, PrivateLinkPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  PrivateLinkStatistics compute(TenantId t) {
    PrivateLinkStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (i; repos.instances.findAll(t)) {
      s.instances++;
      final switch (i.iaasProvider) {
      case IaasProvider.azure:
        s.azureInstances++;
        break;
      case IaasProvider.aws:
        s.awsInstances++;
        break;
      case IaasProvider.gcp:
        s.gcpInstances++;
        break;
      }
      final switch (i.status) {
      case InstanceStatus.ready:
        s.readyInstances++;
        break;
      case InstanceStatus.provisioning:
        s.provisioningInstances++;
        break;
      case InstanceStatus.pending:
        s.pendingInstances++;
        break;
      case InstanceStatus.failed:
        s.failedInstances++;
        break;
      case InstanceStatus.suspended:
        s.suspendedInstances++;
        break;
      }
    }
    auto operated = s.instances - s.suspendedInstances;
    s.availabilityPercent = operated > 0 ? s.readyInstances * 100 / operated : 0;
    foreach (e; repos.endpoints.findAll(t)) {
      s.endpoints++;
      if (e.isReady)
        s.readyEndpoints++;
      else if (e.status == EndpointStatus.pendingAcceptance)
        s.pendingEndpoints++;
      else if (isBroken(e.status))
        s.brokenEndpoints++;
    }
    foreach (b; repos.bindings.findAll(t)) {
      s.bindings++;
      if (b.isActive)
        s.activeBindings++;
      else
        s.revokedBindings++;
      if (b.createdAt.toStdTime >= since)
        s.bindingsLast24h++;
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
