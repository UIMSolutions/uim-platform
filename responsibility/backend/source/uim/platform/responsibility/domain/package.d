/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (workspaces, clusters, SQL warehouses, notebooks,
/// jobs, job runs, Delta tables, data products, experiments, models, users,
/// roles, audit log entries), value types, enumerations, exceptions (with the
/// English and German message catalog) and pure domain services (cluster,
/// warehouse, run and model life cycles, roles). No framework or
/// infrastructure dependencies beyond the typed ids of uim.service.
module uim.platform.responsibility.domain;

public {
  import uim.platform.responsibility.domain.exceptions;
  import uim.platform.responsibility.domain.types;
  import uim.platform.responsibility.domain.enumerations;
  import uim.platform.responsibility.domain.services;
  import uim.platform.responsibility.domain.entities;
}
