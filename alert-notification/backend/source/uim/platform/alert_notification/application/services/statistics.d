/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.alert_notification.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// The numeric members of AnsStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!AnsStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class AnsStatisticsService : IAnsStatisticsService {
  protected AnsRepositories repos;
  protected IClock clock;

  this(AnsRepositories repos, IClock clock) {
    this.repos = repos;
    this.clock = clock;
  }

  AnsStatistics compute(TenantId t) {
    AnsStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    s.conditions = repos.conditions.countAll(t);
    foreach (a; repos.actions.findAll(t)) {
      s.actions++;
      if (a.isEnabled)
        s.enabledActions++;
    }
    foreach (sub; repos.subscriptions.findAll(t)) {
      s.subscriptions++;
      if (!sub.isEnabled)
        s.disabledSubscriptions++;
      else if (sub.isSnoozedAt(now))
        s.snoozedSubscriptions++;
      else
        s.activeSubscriptions++;
    }
    foreach (e; repos.events.findAll(t)) {
      s.events++;
      if (e.createdAt >= since) {
        s.eventsLast24h++;
        if (isCritical(e.severity))
          s.criticalEventsLast24h++;
      }
      if (e.status == EventStatus.unmatched)
        s.unmatchedEvents++;
    }
    foreach (d; repos.deliveries.findAll(t)) {
      if (d.test)
        continue;
      s.deliveries++;
      final switch (d.status) {
      case DeliveryStatus.delivered:
        s.deliveredDeliveries++;
        break;
      case DeliveryStatus.pending:
        s.pendingDeliveries++;
        break;
      case DeliveryStatus.failed:
        s.failedDeliveries++;
        break;
      }
      if (d.isStored)
        s.storedEvents++;
    }
    auto finished = s.deliveredDeliveries + s.failedDeliveries;
    s.deliveryRatePercent = finished > 0 ? s.deliveredDeliveries * 100 / finished : 0;
    auto users = repos.users.findAll(t);
    s.users = users.length;
    s.lockedUsers = users.count!(u => u.isLockedAt(now));
    s.roles = repos.roles.countAll(t);
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.warningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 22 && statisticNames[0] == "conditions");
}
