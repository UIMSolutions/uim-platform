/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (projects, templates, dev spaces, pipelines,
/// build jobs, deployments, service bindings, AI generations, tenants,
/// users, roles, audit log entries), value types (ids, versions, scopes),
/// enumerations, exceptions (with the English and German message catalog)
/// and pure domain services (pipeline stages, releases, quotas of the
/// plans, the Joule generator, roles). No framework or infrastructure
/// dependencies beyond the typed ids of uim.service.
module uim.platform.destination.domain;

public:
  import uim.platform.destination.domain.exceptions;
  import uim.platform.destination.domain.types;
  import uim.platform.destination.domain.enumerations;
  import uim.platform.destination.domain.services;
  import uim.platform.destination.domain.entities;
