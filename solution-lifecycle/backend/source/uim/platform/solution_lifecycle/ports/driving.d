/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// All driving ports, wired by the composition root.
module uim.platform.solution_lifecycle.ports.driving;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

struct SolutionLifecyclePorts {
  // solution lifecycle
  IManageArchives archives;
  IManageSolutions solutions;
  IFollowOperations operations;
  IHousekeeping housekeeping;
  IManageFiles files; /// file storage
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // overview and header
  ISolutionLifecycleStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
