/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (service instances, flags with their variations,
/// targeting rules, users, roles, audit log entries), value types (flag and
/// attribute names, scopes), enumerations, exceptions (with the English and
/// German message catalog) and pure domain services (flag evaluation with
/// sticky percentage rollouts, roles). No framework or infrastructure
/// dependencies beyond the typed ids of uim.service.
module uim.platform.feature_flags.domain;

public:
  import uim.platform.feature_flags.domain.exceptions;
  import uim.platform.feature_flags.domain.types;
  import uim.platform.feature_flags.domain.enumerations;
  import uim.platform.feature_flags.domain.services;
  import uim.platform.feature_flags.domain.entities;

