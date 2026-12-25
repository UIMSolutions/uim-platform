/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.ports.services.client_configuration;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Everything an Agentry client needs after connecting: the version to run,
/// the transmit configurations and the revisions of the data tables.
interface IClientConfigurationService {
  UsecaseResult configurationOf(TenantId tenantId, DeviceId deviceId);
}
