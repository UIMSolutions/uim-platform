/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (queues, printers, documents, print clients,
/// print tasks, users, roles, audit log entries), value types, enumerations,
/// exceptions (with the English and German message catalog) and pure domain
/// services (task life cycle, document formats, roles). No framework or
/// infrastructure dependencies beyond the typed ids of uim.service.
module uim.platform.print.domain;

public {
  import uim.platform.print.domain.exceptions;
  import uim.platform.print.domain.types;
  import uim.platform.print.domain.enumerations;
  import uim.platform.print.domain.services;
  import uim.platform.print.domain.entities;
}
