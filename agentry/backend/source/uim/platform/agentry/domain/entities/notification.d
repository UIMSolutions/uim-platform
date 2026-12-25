/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.domain.entities.notification;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Something the users of a tenant should know. Texts are rendered by the
/// client from kind, subject and detail — in the language of the user.
struct Notification {
  mixin TenantEntity!(NotificationId);

  string kind; /// e.g. "syncFailed", see NotificationCenter
  NotificationPriority priority = NotificationPriority.low;
  string subject; /// name of the affected object
  string detail;
  string targetType; /// resource to open, e.g. "syncs"
  string targetId;
  string audience; /// scope needed to see it
  string[] readBy; /// users who have read it
  string[] dismissedBy;
}
