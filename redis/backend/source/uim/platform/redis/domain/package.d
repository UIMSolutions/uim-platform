/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (carriers, locations, freight orders, shipments,
/// deliveries with their items, warehouse orders and tasks, users, roles,
/// audit log entries), value types, enumerations, exceptions (with the
/// English and German message catalog) and pure domain services (the status
/// networks of the documents, the warehouse order completion, roles). No framework or infrastructure
/// dependencies beyond the typed ids of uim.service.
module uim.platform.redis.domain;

public {
  import uim.platform.redis.domain.exceptions;
  import uim.platform.redis.domain.types;
  import uim.platform.redis.domain.enumerations;
  import uim.platform.redis.domain.services;
  import uim.platform.redis.domain.entities;
}
