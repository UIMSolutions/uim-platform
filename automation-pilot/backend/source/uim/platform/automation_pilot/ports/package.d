/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.automation_pilot.ports;

public {
  import uim.platform.automation_pilot.ports.gateways;
  import uim.platform.automation_pilot.ports.messaging;
  import uim.platform.automation_pilot.ports.repositories;
  import uim.platform.automation_pilot.ports.services;
  import uim.platform.automation_pilot.ports.storages;
  import uim.platform.automation_pilot.ports.usecases;
  import uim.platform.automation_pilot.ports.driving;
}
