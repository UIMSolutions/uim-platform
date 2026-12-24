/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (situation templates, the situations they detect,
/// the action catalog and the automation rules; tenant registry entries,
/// users, roles, audit log entries, stored files), value rules (ids, names,
/// JSON documents, scopes, time), enumerations (incl. the situation state
/// machine), exceptions (with the English and German message catalog) and
/// pure domain services (rule conditions, rule selection, target times, plan
/// quotas, roles). No framework or infrastructure dependencies.
module uim.platform.situation_automation.domain;

public:
  import uim.platform.situation_automation.domain.exceptions;
  import uim.platform.situation_automation.domain.types;
  import uim.platform.situation_automation.domain.enumerations;
  import uim.platform.situation_automation.domain.services;
  import uim.platform.situation_automation.domain.entities;
