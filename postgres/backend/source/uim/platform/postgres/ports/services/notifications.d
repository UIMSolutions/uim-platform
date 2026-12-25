/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the notifications of the header: what needs attention
/// (failed instances, backups and extensions, overdue backups, instances without
/// backup, bindings that expire soon, quotas nearly used up, suspended tenants,
/// locked users, failed logins) and what others changed recently. Computed on request,
/// in the caller's language; the client keeps the read state.
module uim.platform.postgres.ports.services.notifications;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

struct Notification {
  string id; /// stable: the same state keeps its id (read state)
  string kind; /// instanceFailed, backupFailed, extensionFailed, backupsOverdue, unprotectedInstances, bindingsExpiring, quota, suspendedTenant, change, lockedUser, failedLogins
  NotificationPriority priority = NotificationPriority.low;
  string title;
  string description;
  long createdAt; /// std time
  string targetType; /// plan | instance | binding | configuration | backupPolicy | databaseUser | extension | maintenanceWindow | tenant | user | log | ""
  string targetId;
}

interface INotifications {
  /// The notifications for the caller (Read; administrative ones: Admin), most urgent and newest first.
  Notification[] list(TenantId t, const Caller caller, string language);
}
