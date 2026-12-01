/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The complete set of driving ports — what every adapter (REST, OData,
/// CLI, GUI, the housekeeping worker) may call.
module uim.platform.ui_flexibility.ports.driving;

import uim.platform.ui_flexibility;

mixin(ShowModule!());

@safe:

struct FlxPorts {
  // flexibility
  IManageApplications applications;
  IManageChanges changes;
  IManageVariants variants;
  IManageVersions versions;
  IManagePersonalizations personalizations;
  IFlexDataService flexData;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  IFlxStatisticsService statistics;
}
