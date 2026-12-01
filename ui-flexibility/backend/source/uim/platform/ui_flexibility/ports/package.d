/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.ui_flexibility.ports;

public {
  import uim.platform.ui_flexibility.ports.gateways;
  import uim.platform.ui_flexibility.ports.messaging;
  import uim.platform.ui_flexibility.ports.repositories;
  import uim.platform.ui_flexibility.ports.services;
  import uim.platform.ui_flexibility.ports.storages;
  import uim.platform.ui_flexibility.ports.usecases;
  import uim.platform.ui_flexibility.ports.driving;
}
