/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Infrastructure: configuration, security (JWT, PBKDF2),
/// i18n (language of the caller), logging (structured log and persistent
/// audit log), the housekeeping worker, monitoring and the composition root.
module uim.platform.integration_suite.infrastructure;

public {
  import uim.platform.integration_suite.infrastructure.clients;
  import uim.platform.integration_suite.infrastructure.configuration;
  import uim.platform.integration_suite.infrastructure.i18n;
  import uim.platform.integration_suite.infrastructure.logging;
  import uim.platform.integration_suite.infrastructure.monitoring;
  import uim.platform.integration_suite.infrastructure.security;
  import uim.platform.integration_suite.infrastructure.workers;
  import uim.platform.integration_suite.infrastructure.container;
}
