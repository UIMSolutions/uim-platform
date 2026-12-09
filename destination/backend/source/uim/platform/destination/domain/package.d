/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (destinations, fragments, certificates, tenant
/// registry entries, users, roles, audit log entries), value rules (names,
/// URLs, additional properties, scopes, time), enumerations, exceptions
/// (with the English and German message catalog) and pure domain services
/// (configuration rules, lookup resolution, X.509 reading, plan quotas,
/// roles). No framework or infrastructure dependencies beyond the typed ids
/// of uim.service.
module uim.platform.destination.domain;

public:
  import uim.platform.destination.domain.exceptions;
  import uim.platform.destination.domain.types;
  import uim.platform.destination.domain.enumerations;
  import uim.platform.destination.domain.services;
  import uim.platform.destination.domain.entities;
