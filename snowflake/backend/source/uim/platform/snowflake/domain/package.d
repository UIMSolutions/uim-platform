/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (Snowflake accounts with their zero-copy connectors,
/// warehouses, databases, data product shares and roles; provisioning
/// requests; tenant registry entries, users, roles, audit log entries), value
/// rules (ids, names, URLs, JSON documents, scopes, time), enumerations with
/// the state machines, exceptions (with the English and German message
/// catalog) and pure domain services (plan quotas, roles). No framework or
/// infrastructure dependencies.
module uim.platform.snowflake.domain;

public:
  import uim.platform.snowflake.domain.exceptions;
  import uim.platform.snowflake.domain.types;
  import uim.platform.snowflake.domain.enumerations;
  import uim.platform.snowflake.domain.services;
  import uim.platform.snowflake.domain.entities;
