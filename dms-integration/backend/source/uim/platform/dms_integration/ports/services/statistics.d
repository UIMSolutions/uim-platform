/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.dms_integration.ports.services.statistics;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

struct DmsStatistics {
  TenantId tenantId;
  long repositories;
  long activeRepositories;
  long failedRepositories; /// connected repositories whose last check failed
  long folders;
  long documents;
  long draftDocuments;
  long activeDocuments;
  long obsoleteDocuments;
  long archivedDocuments;
  long checkedOutDocuments;
  long restrictedDocuments; /// confidential and strictly confidential
  long expiringDocuments; /// validTo within expiryWarningDays
  long versions;
  long permissions;
  long storageBytes; /// content of all versions
  long checkInsLast24h;
  long uploadsLast24h;
  long repositoryQuota; /// 0 = unlimited
  long documentQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and content entries of the audit log
  long logEntriesLast24h;
  long logWarningsLast24h;
}

interface IDmsStatisticsService {
  DmsStatistics compute(TenantId t);
}
