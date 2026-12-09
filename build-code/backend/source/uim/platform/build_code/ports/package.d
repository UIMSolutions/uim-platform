/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.build_code.ports;

public {
  import uim.platform.build_code.ports.gateways;
  import uim.platform.build_code.ports.messaging;
  import uim.platform.build_code.ports.repositories;
  import uim.platform.build_code.ports.services;
  import uim.platform.build_code.ports.storages;
  import uim.platform.build_code.ports.usecases;
  import uim.platform.build_code.ports.driving;
}
