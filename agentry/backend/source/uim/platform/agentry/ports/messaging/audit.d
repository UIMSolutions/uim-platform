/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.ports.messaging.audit;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Driven port: record who did what.
interface IAuditTrail {
  void record(TenantId tenantId, string actor, string event, string subject, string detail = "", bool success = true);
}
