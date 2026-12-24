/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (MTA archives, the solutions deployed from them,
/// asynchronous operations, subscriptions between tenants; tenant registry
/// entries, users, roles, audit log entries), value rules (ids, versions,
/// names, JSON documents, scopes, time), enumerations, exceptions (with the
/// English and German message catalog) and pure domain services (deployment
/// descriptors, available updates, plan quotas, roles). No framework or infrastructure dependencies.
module uim.platform.solution_lifecycle.domain;

public:
  import uim.platform.solution_lifecycle.domain.exceptions;
  import uim.platform.solution_lifecycle.domain.types;
  import uim.platform.solution_lifecycle.domain.enumerations;
  import uim.platform.solution_lifecycle.domain.services;
  import uim.platform.solution_lifecycle.domain.entities;
