/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.destination.ports;

public {
  import uim.platform.destination.ports.gateways;
  import uim.platform.destination.ports.messaging;
  import uim.platform.destination.ports.repositories;
  import uim.platform.destination.ports.services;
  import uim.platform.destination.ports.storages;
  import uim.platform.destination.ports.usecases;
  import uim.platform.destination.ports.driving;
}
