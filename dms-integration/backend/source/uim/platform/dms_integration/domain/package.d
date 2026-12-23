/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (data connections, insight assets, stored files,
/// tenant registry entries, users, roles, audit log entries), value rules
/// (ids, names, labels, folders, scopes, time), enumerations, exceptions
/// (with the English and German message catalog) and pure domain services
/// (asset and connection lifecycle, plan quotas, roles). No framework or
/// infrastructure dependencies.
module uim.platform.dms_integration.domain;

public:
  import uim.platform.dms_integration.domain.exceptions;
  import uim.platform.dms_integration.domain.types;
  import uim.platform.dms_integration.domain.enumerations;
  import uim.platform.dms_integration.domain.services;
  import uim.platform.dms_integration.domain.entities;
