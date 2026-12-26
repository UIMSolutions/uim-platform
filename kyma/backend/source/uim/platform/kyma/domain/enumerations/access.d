/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Enumerations of tenants and notifications.
module uim.platform.kyma.domain.enumerations.access;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

enum TenantStatus {
  active,
  suspended,
}

enum NotificationSeverity {
  information,
  success,
  warning,
  error,
}
