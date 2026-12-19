/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.keystore.ports.services.statistics;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

struct KstStatistics {
  TenantId tenantId;
  long keystores;
  long activeKeystores;
  long disabledKeystores;
  long accountKeystores; /// level account
  long applicationKeystores; /// level application
  long subscriptionKeystores; /// level subscription
  long protectedKeystores; /// with a stored keystore password
  long entries;
  long certificateEntries; /// trusted and own certificates
  long privateKeyEntries;
  long secretKeyEntries;
  long expiringEntries;
  long expiredEntries;
  long passwords;
  long passwordReads; /// sum of the read counters of the stored passwords
  long lookups; /// sum of the lookup counters of the keystores
  long lookupsLast24h; /// keystores looked up in the last 24 hours
  long keystoreQuota; /// 0 = unlimited
  long entryQuota;
  long passwordQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and operation entries of the audit log
  long logEntriesLast24h;
  long warningsLast24h;
}

interface IKstStatisticsService {
  KstStatistics compute(TenantId t);
}
