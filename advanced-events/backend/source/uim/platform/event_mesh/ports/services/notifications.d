/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the notifications of the header: what needs attention
/// (brokers and bridges that are down, queues that fill up, dead and
/// undelivered messages, quotas nearly used up, suspended tenants, locked users,
/// failed logins) and what others changed recently. Computed on request,
/// in the caller's language; the client keeps the read state.
module uim.platform.event_mesh.ports.services.notifications;

import uim.platform.event_mesh;

mixin(ShowModule!());

@safe:

struct Notification {
  string id; /// stable: the same situation keeps its id (read state)
  string kind; /// brokerDown, bridgeDown, queueBacklog, deadLetters, undelivered, quota, suspendedTenant, change, lockedUser, failedLogins
  NotificationPriority priority = NotificationPriority.low;
  string title;
  string description;
  long createdAt; /// std time
  string targetType; /// broker | queue | topic | subscription | schema | application | bridge | message | tenant | user | log | ""
  string targetId;
}

interface INotifications {
  /// The notifications for the caller (Read; administrative ones: Admin), most urgent and newest first.
  Notification[] list(TenantId t, const Caller caller, string language);
}
