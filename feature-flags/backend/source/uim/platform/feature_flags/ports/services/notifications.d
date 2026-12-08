/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the notifications of the header: what needs attention
/// (expired or expiring temporary flags, unused flags, locked users,
/// failed logins) and what others changed recently. Computed on request,
/// in the caller's language; the client keeps the read state.
module uim.platform.feature_flags.ports.services.notifications;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

struct Notification {
  string id; /// stable: the same situation keeps its id (read state)
  string kind; /// flagExpired, flagExpiring, flagUnused, change, lockedUser, failedLogins
  NotificationPriority priority = NotificationPriority.low;
  string title;
  string description;
  long createdAt; /// std time
  string targetType; /// flag | instance | rule | user | log | ""
  string targetId;
  string parentId; /// e.g. the flag of a rule
}

interface INotifications {
  /// The notifications for the caller (Read; administrative ones: Admin), newest first.
  Notification[] list(TenantId t, const Caller caller, string language);
}
