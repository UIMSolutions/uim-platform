/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the statistics (KPIs of the overview page and the CLI "stats").
module uim.platform.alert_notification.ports.services.statistics;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

struct AnsStatistics {
  TenantId tenantId;
  long conditions;
  long actions;
  long enabledActions;
  long subscriptions;
  long activeSubscriptions; /// enabled and not snoozed
  long snoozedSubscriptions;
  long disabledSubscriptions;
  long events; /// within the retention
  long eventsLast24h;
  long criticalEventsLast24h; /// error and fatal
  long unmatchedEvents;
  long deliveries; /// without tests
  long deliveredDeliveries;
  long pendingDeliveries;
  long failedDeliveries;
  long storedEvents; /// consumer API
  long deliveryRatePercent; /// delivered of the finished deliveries
  long users;
  long lockedUsers;
  long roles;
  long logEntriesLast24h;
  long warningsLast24h;
}

interface IAnsStatisticsService {
  AnsStatistics compute(TenantId t);
}
