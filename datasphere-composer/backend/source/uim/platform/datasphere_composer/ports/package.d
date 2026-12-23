/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.datasphere_composer.ports;

public {
  import uim.platform.datasphere_composer.ports.gateways;
  import uim.platform.datasphere_composer.ports.messaging;
  import uim.platform.datasphere_composer.ports.repositories;
  import uim.platform.datasphere_composer.ports.services;
  import uim.platform.datasphere_composer.ports.storages;
  import uim.platform.datasphere_composer.ports.usecases;
  import uim.platform.datasphere_composer.ports.driving;
}
