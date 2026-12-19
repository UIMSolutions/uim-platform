/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The complete set of driving ports — what every adapter (REST, OData,
/// CLI, GUI, the housekeeping worker) may call.
module uim.platform.keystore.ports.driving;

import uim.platform.keystore;

mixin(ShowModule!());

@safe:

struct KstPorts {
  // keystores
  IManageKeystores keystores;
  IManageKeyEntries entries;
  IManageKeyPasswords passwords;
  ILookupKeystores lookup;
  IHousekeeping housekeeping;
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // overview and header
  IKstStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
