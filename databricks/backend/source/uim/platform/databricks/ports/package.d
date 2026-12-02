/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.databricks.ports;

public {
  import uim.platform.databricks.ports.gateways;
  import uim.platform.databricks.ports.messaging;
  import uim.platform.databricks.ports.repositories;
  import uim.platform.databricks.ports.services;
  import uim.platform.databricks.ports.storages;
  import uim.platform.databricks.ports.usecases;
  import uim.platform.databricks.ports.driving;
}
