/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.keystore.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.keystore;

mixin(ShowModule!());

@safe:

/// The numeric members of KstStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!KstStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class KstStatisticsService : IKstStatisticsService {
  protected KstRepositories repos;
  protected IClock clock;
  protected KstPolicy policy;

  this(KstRepositories repos, IClock clock, KstPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  KstStatistics compute(TenantId t) {
    KstStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (k; repos.keystores.findAll(t)) {
      s.keystores++;
      if (k.isActive)
        s.activeKeystores++;
      else
        s.disabledKeystores++;
      final switch (k.level) {
      case KeystoreLevel.account:
        s.accountKeystores++;
        break;
      case KeystoreLevel.application:
        s.applicationKeystores++;
        break;
      case KeystoreLevel.subscription:
        s.subscriptionKeystores++;
        break;
      }
      if (k.hasPassword)
        s.protectedKeystores++;
      s.lookups += k.lookups;
      if (k.lastLookupAt >= since)
        s.lookupsLast24h++;
    }
    foreach (e; repos.entries.findAll(t)) {
      s.entries++;
      if (isCertificate(e.entryType))
        s.certificateEntries++;
      else if (e.entryType == KeyEntryType.privateKey)
        s.privateKeyEntries++;
      else
        s.secretKeyEntries++;
      auto status = e.statusAt(now, policy.certificateWarningDays);
      if (status == ValidityStatus.expired)
        s.expiredEntries++;
      else if (status == ValidityStatus.expiring)
        s.expiringEntries++;
    }
    foreach (p; repos.passwords.findAll(t)) {
      s.passwords++;
      s.passwordReads += p.reads;
    }
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        auto q = entry.quota;
        s.keystoreQuota = q.keystores;
        s.entryQuota = q.entries;
        s.passwordQuota = q.passwords;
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
  assert(statisticNames.length == 28 && statisticNames[0] == "keystores");
}
