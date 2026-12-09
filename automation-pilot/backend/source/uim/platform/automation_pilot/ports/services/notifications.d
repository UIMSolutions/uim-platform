/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the notifications of the header: what needs attention
/// (failed and long running builds, production releases awaiting a
/// decision, own running dev spaces, quotas nearly used up, suspended
/// tenants, locked users, failed logins) and what others changed recently.
/// Computed on request, in the caller's language; the client keeps the read
/// state.
module uim.platform.automation_pilot.ports.services.notifications;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

struct Notification {
  string id; /// stable: the same situation keeps its id (read state)
  string kind; /// failedJob, longJob, pendingDeployment, devSpaceRunning, quota, suspendedTenant, change, lockedUser, failedLogins
  NotificationPriority priority = NotificationPriority.low;
  string title;
  string description;
  long createdAt; /// std time
  string targetType; /// project | template | devSpace | pipeline | job | deployment | binding | generation | tenant | user | log | ""
  string targetId;
  string parentId; /// e.g. the project of a job
}

interface INotifications {
  /// The notifications for the caller (Read; administrative ones: Admin), newest first.
  Notification[] list(TenantId t, const Caller caller, string language);
}
