/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Infrastructure: configuration, security (JWT, PBKDF2),
/// i18n (language of the caller), logging (structured log and persistent
/// audit log), the housekeeping worker, monitoring and the composition root.
module uim.platform.build_code.infrastructure;

public {
  import uim.platform.build_code.infrastructure.clients;
  import uim.platform.build_code.infrastructure.configuration;
  import uim.platform.build_code.infrastructure.i18n;
  import uim.platform.build_code.infrastructure.logging;
  import uim.platform.build_code.infrastructure.monitoring;
  import uim.platform.build_code.infrastructure.security;
  import uim.platform.build_code.infrastructure.workers;
  import uim.platform.build_code.infrastructure.container;
}
