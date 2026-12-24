/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.snowflake.ports;

public {
  import uim.platform.snowflake.ports.gateways;
  import uim.platform.snowflake.ports.messaging;
  import uim.platform.snowflake.ports.repositories;
  import uim.platform.snowflake.ports.services;
  import uim.platform.snowflake.ports.storages;
  import uim.platform.snowflake.ports.usecases;
  import uim.platform.snowflake.ports.driving;
}
