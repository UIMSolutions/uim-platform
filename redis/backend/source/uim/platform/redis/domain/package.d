/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (service plans, service instances with their
/// configuration and usage counters, bindings with credentials, access
/// rules, backups, cache entries, users, roles, audit log entries), value
/// types (names, CIDR blocks), enumerations, exceptions (with the English
/// and German message catalog) and pure domain services (status networks,
/// eviction, access rule evaluation, roles). No framework or infrastructure
/// dependencies beyond the typed ids of uim.service.
module uim.platform.redis.domain;

public {
  import uim.platform.redis.domain.exceptions;
  import uim.platform.redis.domain.types;
  import uim.platform.redis.domain.enumerations;
  import uim.platform.redis.domain.services;
  import uim.platform.redis.domain.entities;
}
