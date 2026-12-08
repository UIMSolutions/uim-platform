/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Ports: driving interfaces (use cases, application services) and driven
/// interfaces (repositories, storages, gateways, messaging).
module uim.platform.alert_notification.ports;

public {
  import uim.platform.alert_notification.ports.gateways;
  import uim.platform.alert_notification.ports.messaging;
  import uim.platform.alert_notification.ports.repositories;
  import uim.platform.alert_notification.ports.services;
  import uim.platform.alert_notification.ports.storages;
  import uim.platform.alert_notification.ports.usecases;
  import uim.platform.alert_notification.ports.driving;
}
