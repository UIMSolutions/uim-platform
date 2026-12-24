/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// All driving ports, wired by the composition root.
module uim.platform.html_repository.ports.driving;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

struct HtmlRepositoryPorts {
  // repository
  IManageAppHosts hosts;
  IManageApps apps;
  IManageVersions versions;
  IManageAppFiles files;
  IManageRoutes routes;
  IDeploymentHistory deployments;
  IDeliverContent content;
  IHousekeeping housekeeping;
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // overview and header
  IHtmlRepositoryStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
