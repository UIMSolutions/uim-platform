/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.event_mesh.ports.services.statistics;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

struct EventMeshStatistics {
  TenantId tenantId;
  long brokers;
  long runningBrokers; /// running or degraded
  long queues;
  long topics;
  long subscriptions;
  long activeSubscriptions;
  long applications;
  long schemas;
  long bridges;
  long activeBridges; /// active or degraded
  long messages; /// all kept messages (copies)
  long pendingMessages;
  long deliveredMessages; /// with a consumer, not acknowledged yet
  long acknowledgedMessages;
  long deadLetteredMessages;
  long rejectedMessages;
  long expiredMessages;
  long publicationsLast24h;
  long brokerQuota; /// 0 = unlimited
  long queueQuota;
  long messageQuota; /// publications per day
  long tenants; /// registered (provider tenant)
  long suspendedTenants;
  long users;
  long lockedUsers;
  long roles;
  long changesLast24h; /// configuration entries of the audit log
  long logEntriesLast24h;
  long logWarningsLast24h;
}

interface IEventMeshStatisticsService {
  EventMeshStatistics compute(TenantId t);
}
