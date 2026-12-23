/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (applications with pages, data entities,
/// connections, flows, builds and members; UI components; tenant registry
/// entries, users, roles, audit log entries), value objects (findings), value
/// rules (ids, names, routes, JSON documents, scopes, time), enumerations,
/// exceptions (with the English and German message catalog) and pure domain
/// services (application check, bundler, plan quotas, roles). No framework or
/// infrastructure dependencies.
module uim.platform.build_apps.domain;

public:
  import uim.platform.build_apps.domain.exceptions;
  import uim.platform.build_apps.domain.types;
  import uim.platform.build_apps.domain.enumerations;
  import uim.platform.build_apps.domain.services;
  import uim.platform.build_apps.domain.entities;
