/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services, the print
/// client protocol) and driven interfaces (repositories, storages, gateways,
/// messaging).
module uim.platform.print.ports;

public {
  import uim.platform.print.ports.gateways;
  import uim.platform.print.ports.messaging;
  import uim.platform.print.ports.repositories;
  import uim.platform.print.ports.services;
  import uim.platform.print.ports.storages;
  import uim.platform.print.ports.usecases;
  import uim.platform.print.ports.driving;
}
