/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.analytics.ports;

public {
  import uim.platform.analytics.ports.gateways;
  import uim.platform.analytics.ports.messaging;
  import uim.platform.analytics.ports.repositories;
  import uim.platform.analytics.ports.services;
  import uim.platform.analytics.ports.storages;
  import uim.platform.analytics.ports.usecases;
  import uim.platform.analytics.ports.driving;
}
