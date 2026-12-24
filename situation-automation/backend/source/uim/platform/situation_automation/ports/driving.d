/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// All driving ports, wired by the composition root.
module uim.platform.situation_automation.ports.driving;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

struct SituationAutomationPorts {
  // automation
  IManageTemplates templates;
  IManageSituations situations;
  IManageActions actions;
  IManageRules rules;
  IHousekeeping housekeeping;
  // multi tenancy
  IManageTenants tenants;
  // identity and access management
  IAuthenticate authentication;
  IManageUsers users;
  IManageRoles roles;
  IAuditLog auditLog;
  // file storage
  IManageFiles files;
  // overview and header
  ISituationAutomationStatisticsService statistics;
  INotifications notifications;
  ISearch search;
}
