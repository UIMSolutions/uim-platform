/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.html_repository.ports;

public {
  import uim.platform.html_repository.ports.gateways;
  import uim.platform.html_repository.ports.messaging;
  import uim.platform.html_repository.ports.repositories;
  import uim.platform.html_repository.ports.services;
  import uim.platform.html_repository.ports.storages;
  import uim.platform.html_repository.ports.usecases;
  import uim.platform.html_repository.ports.driving;
}
