/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.customer_identity.ports;

public {
  import uim.platform.customer_identity.ports.gateways;
  import uim.platform.customer_identity.ports.messaging;
  import uim.platform.customer_identity.ports.repositories;
  import uim.platform.customer_identity.ports.services;
  import uim.platform.customer_identity.ports.storages;
  import uim.platform.customer_identity.ports.usecases;
  import uim.platform.customer_identity.ports.driving;
}
