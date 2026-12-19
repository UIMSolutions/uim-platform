/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.integration_suite.ports.services.statistics;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct IsuStatistics {
  TenantId tenantId;
  long packages;
  long releasedPackages;
  long flows;
  long deployedFlows;
  long failedDeployments;
  long flowsWithChanges; /// started, but the design time is ahead of the runtime
  long mappings;
  long messagesLast24h;
  long completedLast24h;
  long failedLast24h;
  long openFailures; /// failed messages that were neither retried nor cancelled
  long successRatePercent; /// messages of the last 24 hours
  long meanDurationMs; /// messages of the last 24 hours
  long apiProxies;
  long publishedApis;
  long apiProducts;
  long queues;
  long queuedMessages;
  long fullQueues;
  long subscriptions;
  long partners;
  long activePartners;
  long webhooks;
  long failingWebhooks;
  long accounts;
  long flowQuota; /// 0 = unlimited
  long messageQuota; /// per day
  long apiProxyQuota;
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration and operation entries of the audit log
  long logEntriesLast24h;
  long warningsLast24h;
}

interface IIsuStatisticsService {
  IsuStatistics compute(TenantId t);
}
