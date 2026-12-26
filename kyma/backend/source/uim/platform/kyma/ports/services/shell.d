/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the application shell: notification centre and central search.
module uim.platform.kyma.ports.services.shell;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

interface INotificationService {
  void notify(KymaNotification notification);
  /// Newest first, only what the caller may see.
  NotificationView[] list(KymaCaller caller);
  void markRead(KymaCaller caller, NotificationId id);
  void markAllRead(KymaCaller caller);
}

interface ISearchService {
  /// Case-insensitive search over all resources the caller may see.
  SearchHit[] search(KymaCaller caller, string query, size_t limit = 50);
}
