/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.domain.entities.transmit_configuration;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// How a client talks to the server on a kind of network (Agentry transmit
/// configuration).
struct TransmitConfiguration {
  mixin TenantEntity!(TransmitConfigurationId);

  MobileApplicationId applicationId;
  string name;
  string description;
  ConnectType connectType = ConnectType.any;
  int priority = 10; /// lower values are tried first
  bool stayLoggedIn;
  bool pushEnabled;
  bool backgroundSync;
  bool compression = true;
  int pollingIntervalSeconds; /// 0 = no polling
  int timeoutSeconds = 60;
  int retryCount = 3;
  bool isActive = true;
}
