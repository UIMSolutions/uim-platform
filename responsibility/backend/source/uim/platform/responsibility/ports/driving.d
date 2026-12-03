/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The complete set of driving ports — what every adapter (REST, OData,
/// CLI, GUI, the housekeeping worker) may call.
module uim.platform.responsibility.ports.driving;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

struct RspPorts {
  // organization
  IManageCategories categories;
  IManageTeamTypes teamTypes;
  IManageTeams teams;
  IManageMembers members;
  IManageFunctions functions;
  // responsibilities
  IManageContexts contexts;
  IManageRules rules;
  IManageDefinitions definitions;
  IDetermineAgents determination;
  IDeterminationLogs determinationLogs;
  IHousekeeping housekeeping;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  IRspStatisticsService statistics;
}
