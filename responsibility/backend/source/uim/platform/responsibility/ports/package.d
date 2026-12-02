/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.responsibility.ports;

public {
  import uim.platform.responsibility.ports.gateways;
  import uim.platform.responsibility.ports.messaging;
  import uim.platform.responsibility.ports.repositories;
  import uim.platform.responsibility.ports.services;
  import uim.platform.responsibility.ports.storages;
  import uim.platform.responsibility.ports.usecases;
  import uim.platform.responsibility.ports.driving;
}
