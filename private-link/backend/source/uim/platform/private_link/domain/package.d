/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (service instances with their private endpoints and
/// the bindings of applications; tenant registry entries, users, roles, audit
/// log entries), value rules (ids, names, IP addresses, host names, ports,
/// regions, provider resource ids, JSON documents, scopes, time),
/// enumerations (incl. the endpoint state machine), exceptions (with the
/// English and German message catalog) and pure domain services (instance
/// state, endpoint resolution, plan quotas, roles). No framework or
/// infrastructure dependencies.
module uim.platform.private_link.domain;

public:
  import uim.platform.private_link.domain.exceptions;
  import uim.platform.private_link.domain.types;
  import uim.platform.private_link.domain.enumerations;
  import uim.platform.private_link.domain.services;
  import uim.platform.private_link.domain.entities;
