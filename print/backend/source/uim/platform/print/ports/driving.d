/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The complete set of driving ports — what every adapter (REST, OData,
/// print client API, CLI, GUI, the housekeeping worker) may call.
module uim.platform.print.ports.driving;

import uim.platform.print;

mixin(ShowModule!());

@safe:

struct PrtPorts {
  // printing
  IManageQueues queues;
  IManagePrinters printers;
  IManageDocuments documents;
  IManageClients clients;
  IManageTasks tasks;
  IPrintClientProtocol clientProtocol;
  IHousekeeping housekeeping;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  IPrtStatisticsService statistics;
}
