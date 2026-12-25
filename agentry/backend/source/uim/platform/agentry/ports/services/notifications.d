/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.ports.services.notifications;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

interface INotifications {
  /// Visible notifications of a user, newest first.
  Notification[] list(TenantId tenantId, string userName, const string[] scopes);
  /// Mark notifications as read (all visible ones if ids is empty). Returns the number changed.
  size_t markRead(TenantId tenantId, string userName, const string[] scopes, const string[] ids);
  /// Hide a notification for this user.
  bool dismiss(TenantId tenantId, string userName, const string[] scopes, string id);
}
