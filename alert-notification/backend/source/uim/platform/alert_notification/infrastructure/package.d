/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Infrastructure: configuration, security (JWT, PBKDF2),
/// i18n (language of the caller), logging (structured log and persistent
/// audit log), the housekeeping worker, monitoring and the composition root.
module uim.platform.alert_notification.infrastructure;

public {
  import uim.platform.alert_notification.infrastructure.clients;
  import uim.platform.alert_notification.infrastructure.configuration;
  import uim.platform.alert_notification.infrastructure.i18n;
  import uim.platform.alert_notification.infrastructure.logging;
  import uim.platform.alert_notification.infrastructure.monitoring;
  import uim.platform.alert_notification.infrastructure.security;
  import uim.platform.alert_notification.infrastructure.workers;
  import uim.platform.alert_notification.infrastructure.container;
}
