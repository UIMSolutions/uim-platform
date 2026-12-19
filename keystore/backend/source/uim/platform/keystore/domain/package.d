/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (keystores, key entries, stored passwords, tenant
/// registry entries, users, roles, audit log entries), value rules (names,
/// aliases, scopes, time), enumerations, exceptions (with the English and
/// German message catalog) and pure domain services (lookup resolution,
/// X.509 and PEM reading, plan quotas, roles). No framework or infrastructure dependencies beyond the typed ids
/// of uim.service.
module uim.platform.keystore.domain;

public:
  import uim.platform.keystore.domain.exceptions;
  import uim.platform.keystore.domain.types;
  import uim.platform.keystore.domain.enumerations;
  import uim.platform.keystore.domain.services;
  import uim.platform.keystore.domain.entities;
