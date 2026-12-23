/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.private_link.ports;

public {
  import uim.platform.private_link.ports.gateways;
  import uim.platform.private_link.ports.messaging;
  import uim.platform.private_link.ports.repositories;
  import uim.platform.private_link.ports.services;
  import uim.platform.private_link.ports.storages;
  import uim.platform.private_link.ports.usecases;
  import uim.platform.private_link.ports.driving;
}
