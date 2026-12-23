/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.dms_integration.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// The numeric members of DmsStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!DmsStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class DmsStatisticsService : IDmsStatisticsService {
  protected DmsRepositories repos;
  protected IClock clock;
  protected DmsPolicy policy;

  this(DmsRepositories repos, IClock clock, DmsPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  DmsStatistics compute(TenantId t) {
    DmsStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (r; repos.repositories.findAll(t)) {
      s.repositories++;
      if (r.status == RepositoryStatus.active)
        s.activeRepositories++;
      if (r.lastError.length)
        s.failedRepositories++;
      s.storageBytes += repositoryUsage(repos, t, r.id);
    }
    s.folders = repos.folders.countAll(t);
    auto expiry = plusDays(now, policy.expiryWarningDays);
    foreach (d; repos.documents.findAll(t)) {
      s.documents++;
      final switch (d.status) {
      case DocumentStatus.draft:
        s.draftDocuments++;
        break;
      case DocumentStatus.active:
        s.activeDocuments++;
        break;
      case DocumentStatus.obsolete:
        s.obsoleteDocuments++;
        break;
      case DocumentStatus.archived:
        s.archivedDocuments++;
        break;
      }
      if (d.isCheckedOut)
        s.checkedOutDocuments++;
      if (d.isRestricted)
        s.restrictedDocuments++;
      if (d.status == DocumentStatus.active && d.validTo.length && !d.isExpiredAt(now) && d.isExpiredAt(expiry))
        s.expiringDocuments++;
    }
    s.versions = repos.versions.countAll(t);
    s.permissions = repos.permissions.countAll(t);
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        s.repositoryQuota = entry.quota.repositories;
        s.documentQuota = entry.quota.documents;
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
    foreach (e; repos.logs.findSince(t, since)) {
      if (e.category == LogCategory.configuration || e.category == LogCategory.content)
        s.changesLast24h++;
      if (e.eventType == "document.checkedIn")
        s.checkInsLast24h++;
      else if (e.eventType == "document.contentUpdated")
        s.uploadsLast24h++;
    }
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.logWarningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 27 && statisticNames[0] == "repositories");
}
