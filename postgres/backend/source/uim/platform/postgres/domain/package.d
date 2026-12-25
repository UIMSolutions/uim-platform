/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (service plans, instances and what belongs to them:
/// bindings, configuration, backup policy, database users, extensions,
/// maintenance window; tenant registry entries, users, roles, audit log
/// entries), value rules (ids, names, schedules, JSON documents, scopes,
/// time), enumerations with the state machines, exceptions (with the English
/// and German message catalog) and pure domain services (tenant quotas,
/// roles). No framework or infrastructure dependencies.
module uim.platform.postgres.domain;

public:
  import uim.platform.postgres.domain.exceptions;
  import uim.platform.postgres.domain.types;
  import uim.platform.postgres.domain.enumerations;
  import uim.platform.postgres.domain.services;
  import uim.platform.postgres.domain.entities;
