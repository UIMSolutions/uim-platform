/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the notifications of the header: what needs attention
/// (escalated and overdue situations, unassigned critical ones, the
/// caller's own situations, quotas nearly used up, suspended tenants, locked
/// users, failed logins) and what others changed recently. Computed on request,
/// in the caller's language; the client keeps the read state.
module uim.platform.situation_automation.ports.services.notifications;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

struct Notification {
  string id; /// stable: the same situation keeps its id (read state)
  string kind; /// situationEscalated, situationOverdue, situationCritical, situationAssigned, quota, suspendedTenant, change, lockedUser, failedLogins
  NotificationPriority priority = NotificationPriority.low;
  string title;
  string description;
  long createdAt; /// std time
  string targetType; /// template | situation | action | rule | tenant | user | log | ""
  string targetId;
}

interface INotifications {
  /// The notifications for the caller (Read; administrative ones: Admin), most urgent and newest first.
  Notification[] list(TenantId t, const Caller caller, string language);
}
