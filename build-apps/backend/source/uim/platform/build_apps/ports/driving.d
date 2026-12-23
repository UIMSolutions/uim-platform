/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// All driving ports, wired by the composition root.
module uim.platform.build_apps.ports.driving;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

struct BuildAppsPorts {
  // design
  IManageApplications applications;
  IManagePages pages;
  IManageComponents components;
  IManageEntities entities;
  IManageConnections connections;
  IManageFlows flows;
  IManageMembers members;
  // build and operation
  IBuild builds;
  IHousekeeping housekeeping;
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // overview and header
  IBuildAppsStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
