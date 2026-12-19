/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (integration packages, flows, message mappings,
/// API proxies and products, queues, topic subscriptions, trading partners,
/// message logs, webhooks, service accounts, tenants, users, roles, audit
/// log entries), value types (ids, versions, base paths, topics, scopes,
/// time), enumerations, exceptions (with the English and German message
/// catalog) and pure domain services (the simulated integration runtime,
/// quotas of the plans, roles). No framework or infrastructure dependencies
/// beyond the typed ids of uim.service.
module uim.platform.integration_suite.domain;

public:
  import uim.platform.integration_suite.domain.exceptions;
  import uim.platform.integration_suite.domain.types;
  import uim.platform.integration_suite.domain.enumerations;
  import uim.platform.integration_suite.domain.services;
  import uim.platform.integration_suite.domain.entities;
