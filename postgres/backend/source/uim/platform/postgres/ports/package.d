/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.postgres.ports;

public {
  import uim.platform.postgres.ports.gateways;
  import uim.platform.postgres.ports.messaging;
  import uim.platform.postgres.ports.repositories;
  import uim.platform.postgres.ports.services;
  import uim.platform.postgres.ports.storages;
  import uim.platform.postgres.ports.usecases;
  import uim.platform.postgres.ports.driving;
}
