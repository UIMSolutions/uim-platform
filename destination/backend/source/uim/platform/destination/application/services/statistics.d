/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.destination.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.destination;

mixin(ShowModule!());

@safe:

/// The numeric members of DstStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!DstStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class DstStatisticsService : IDstStatisticsService {
  protected DstRepositories repos;
  protected IClock clock;
  protected DstPolicy policy;

  this(DstRepositories repos, IClock clock, DstPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  DstStatistics compute(TenantId t) {
    DstStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (d; repos.destinations.findAll(t)) {
      s.destinations++;
      if (d.isActive)
        s.activeDestinations++;
      else
        s.inactiveDestinations++;
      if (d.destinationType == DestinationType.http)
        s.httpDestinations++;
      if (d.proxyType == ProxyType.onPremise)
        s.onPremiseDestinations++;
      if (isOAuth2(d.authentication))
        s.oauthDestinations++;
      if (d.level == DestinationLevel.serviceInstance)
        s.instanceDestinations++;
      if (d.checkStatus != ConnectionStatus.unchecked)
        s.checkedDestinations++;
      if (d.checkStatus == ConnectionStatus.failed)
        s.failedChecks++;
      s.lookups += d.lookups;
      if (d.lastLookupAt >= since)
        s.lookupsLast24h++;
    }
    s.fragments = repos.fragments.countAll(t);
    foreach (c; repos.certificates.findAll(t)) {
      s.certificates++;
      if (c.kind == CertificateKind.keystore)
        s.keystores++;
      else
        s.truststores++;
      auto status = c.statusAt(now, policy.certificateWarningDays);
      if (status == CertificateStatus.expired)
        s.expiredCertificates++;
      else if (status == CertificateStatus.expiring)
        s.expiringCertificates++;
    }
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        auto q = entry.quota;
        s.destinationQuota = q.destinations;
        s.certificateQuota = q.certificates;
        s.fragmentQuota = q.fragments;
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
  assert(statisticNames.length == 28 && statisticNames[0] == "destinations");
}
