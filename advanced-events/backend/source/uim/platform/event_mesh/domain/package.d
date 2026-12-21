/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (broker services, queues, topics, subscriptions,
/// messages, schemas, applications, mesh bridges, tenant registry entries,
/// users, roles, audit log entries), value rules (ids, names, scopes, time),
/// enumerations, exceptions (with the English and German message catalog)
/// and pure domain services (topic matching, selectors, schema checks, plan
/// quotas, roles). No framework or infrastructure dependencies.
module uim.platform.event_mesh.domain;

public:
  import uim.platform.event_mesh.domain.exceptions;
  import uim.platform.event_mesh.domain.types;
  import uim.platform.event_mesh.domain.enumerations;
  import uim.platform.event_mesh.domain.services;
  import uim.platform.event_mesh.domain.entities;
