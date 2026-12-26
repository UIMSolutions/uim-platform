/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An entry of the notification centre. Entries hold a kind and arguments, not a
/// text: every client renders them in the language of its user.
module uim.platform.kyma.domain.entities.notification;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

struct KymaNotification {
  mixin TenantEntity!NotificationId;

  string kind; /// e.g. "settled", "deleted", "userLocked"
  NotificationSeverity severity;
  string[] arguments;
  string targetType; /// resource type, e.g. "function" ("" = none)
  string targetId;
  string audience; /// scope needed to see the entry
  string[] readBy; /// user ids

  bool isReadBy(UserId user) const {
    return readBy.canFind(idText(user));
  }
}
