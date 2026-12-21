/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.event_mesh.ports;

public {
  import uim.platform.event_mesh.ports.gateways;
  import uim.platform.event_mesh.ports.messaging;
  import uim.platform.event_mesh.ports.repositories;
  import uim.platform.event_mesh.ports.services;
  import uim.platform.event_mesh.ports.storages;
  import uim.platform.event_mesh.ports.usecases;
  import uim.platform.event_mesh.ports.driving;
}
