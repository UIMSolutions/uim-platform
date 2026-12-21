/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (ABAP programs, compilation jobs, tenant registry
/// entries, users, roles, audit log entries), value objects (tokens,
/// diagnostics), value rules (ids, names, scopes, time), enumerations,
/// exceptions (with the English and German message catalog) and pure domain
/// services (the compiler pipeline, plan quotas, roles). No framework or
/// infrastructure dependencies.
module uim.platform.abap_compiler.domain;

public:
  import uim.platform.abap_compiler.domain.exceptions;
  import uim.platform.abap_compiler.domain.types;
  import uim.platform.abap_compiler.domain.enumerations;
  import uim.platform.abap_compiler.domain.services;
  import uim.platform.abap_compiler.domain.entities;
