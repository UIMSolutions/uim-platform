/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Infrastructure layer: configuration, security, logging, technical
/// clients and the composition root.
module neko.platform.architecture.infrastructure;

public {
  import neko.platform.architecture.infrastructure.configuration;
  import neko.platform.architecture.infrastructure.logging;
  import neko.platform.architecture.infrastructure.security;
  import neko.platform.architecture.infrastructure.clients;
  import neko.platform.architecture.infrastructure.container;
}
