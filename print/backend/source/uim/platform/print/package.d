/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Print Service (SAP BTP Print Service style): print queues routed to
/// printers, print clients that fetch and print the tasks of their printers,
/// documents, print tasks with a full life cycle, the built-in JWT login
/// with users and roles (identity and access management) and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.print;

public {
  import uim.service;
  import uim.service.presentation.odata;
  import uim.service.presentation.cli;
  import uim.platform.print.domain;
  import uim.platform.print.ports;
  import uim.platform.print.application;
  import uim.platform.print.persistence;
  import uim.platform.print.infrastructure;
  import uim.platform.print.presentation;
}
