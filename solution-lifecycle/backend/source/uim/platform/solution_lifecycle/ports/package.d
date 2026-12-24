/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.solution_lifecycle.ports;

public {
  import uim.platform.solution_lifecycle.ports.gateways;
  import uim.platform.solution_lifecycle.ports.messaging;
  import uim.platform.solution_lifecycle.ports.repositories;
  import uim.platform.solution_lifecycle.ports.services;
  import uim.platform.solution_lifecycle.ports.storages;
  import uim.platform.solution_lifecycle.ports.usecases;
  import uim.platform.solution_lifecycle.ports.driving;
}
