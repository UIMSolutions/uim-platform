/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The complete set of driving ports — what every adapter (REST, OData,
/// CLI, GUI, the housekeeping worker) may call.
module uim.platform.feature_flags.ports.driving;

import uim.platform.feature_flags;

mixin(ShowModule!());

@safe:

struct FflPorts {
  // routing configuration
  IManageConditions conditions;
  IManageActions actions;
  IManageSubscriptions subscriptions;
  // events and their deliveries
  IManageEvents events;
  IManageDeliveries deliveries;
  IHousekeeping housekeeping;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  IAnsStatisticsService statistics;
}
