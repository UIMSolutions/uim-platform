/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.event_mesh.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

/// The numeric members of EventMeshStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!EventMeshStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class EventMeshStatisticsService : IEventMeshStatisticsService {
  protected EventMeshRepositories repos;
  protected IClock clock;
  protected EventMeshPolicy policy;

  this(EventMeshRepositories repos, IClock clock, EventMeshPolicy policy) {
    this.repos = repos;
    this.clock = clock;
    this.policy = policy;
  }

  EventMeshStatistics compute(TenantId t) {
    EventMeshStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    foreach (b; repos.brokers.findAll(t)) {
      s.brokers++;
      if (isOperational(b.status))
        s.runningBrokers++;
    }
    s.queues = repos.queues.countAll(t);
    s.topics = repos.topics.countAll(t);
    foreach (e; repos.subscriptions.findAll(t)) {
      s.subscriptions++;
      if (e.status == SubscriptionStatus.active)
        s.activeSubscriptions++;
    }
    s.applications = repos.applications.countAll(t);
    s.schemas = repos.schemas.countAll(t);
    foreach (b; repos.bridges.findAll(t)) {
      s.bridges++;
      if (b.status == BridgeStatus.active || b.status == BridgeStatus.degraded)
        s.activeBridges++;
    }
    foreach (m; repos.messages.findAll(t)) {
      s.messages++;
      final switch (m.status) {
      case MessageStatus.pending:
        s.pendingMessages++;
        break;
      case MessageStatus.delivered:
        s.deliveredMessages++;
        break;
      case MessageStatus.acknowledged:
        s.acknowledgedMessages++;
        break;
      case MessageStatus.rejected:
        s.rejectedMessages++;
        break;
      case MessageStatus.expired:
        s.expiredMessages++;
        break;
      case MessageStatus.deadLettered:
        s.deadLetteredMessages++;
        break;
      }
    }
    s.publicationsLast24h = repos.messages.publicationsSince(t, since);
    auto provider = TenantId(policy.providerTenant);
    if (t != provider) {
      auto entry = repos.tenants.findById(provider, TenantEntryId(t.value));
      if (!entry.isNull) {
        s.brokerQuota = entry.quota.brokers;
        s.queueQuota = entry.quota.queues;
        s.messageQuota = entry.quota.messagesPerDay;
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
      if (e.category == LogCategory.configuration)
        s.changesLast24h++;
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.logWarningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 29 && statisticNames[0] == "brokers");
}
