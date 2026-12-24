/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (app hosts, HTML5 applications with their versions,
/// files, routes and deployments; tenant registry entries, users, roles,
/// audit log entries), value rules (ids, names, application names, version
/// codes, file and route paths, JSON documents, scopes, time), enumerations
/// (incl. the version state machine), exceptions (with the English and German
/// message catalog) and pure domain services (route resolution,
/// deployability, plan quotas, roles, content types). No framework or
/// infrastructure dependencies.
module uim.platform.html_repository.domain;

public:
  import uim.platform.html_repository.domain.exceptions;
  import uim.platform.html_repository.domain.types;
  import uim.platform.html_repository.domain.enumerations;
  import uim.platform.html_repository.domain.services;
  import uim.platform.html_repository.domain.entities;
