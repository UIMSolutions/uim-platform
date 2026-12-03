/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (team categories, team types, teams, team
/// members, member functions, responsibility contexts, rules and
/// definitions, determination logs, users, roles, audit log entries), value
/// types, enumerations, exceptions (with the English and German message
/// catalog) and pure domain services (agent determination, the business rule
/// expressions, the team hierarchy, roles). No framework or infrastructure
/// dependencies beyond the typed ids of uim.service.
module uim.platform.responsibility.domain;

public {
  import uim.platform.responsibility.domain.exceptions;
  import uim.platform.responsibility.domain.types;
  import uim.platform.responsibility.domain.enumerations;
  import uim.platform.responsibility.domain.services;
  import uim.platform.responsibility.domain.entities;
}
