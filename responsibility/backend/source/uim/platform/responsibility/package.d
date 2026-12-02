/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Responsibility Platform Service (SAP Responsibility / SAP Business Data Cloud
/// style): workspaces, all-purpose and job clusters, SQL warehouses,
/// notebooks, jobs and job runs, Unity Catalog Delta tables, SAP BDC data
/// products, MLflow experiments and registered models — plus the built-in
/// JWT login with users and roles (identity and access management) and an
/// audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.responsibility;

public {
  import uim.service;
  import uim.service.presentation.odata;
  import uim.service.presentation.cli;
  import uim.platform.responsibility.domain;
  import uim.platform.responsibility.ports;
  import uim.platform.responsibility.application;
  import uim.platform.responsibility.persistence;
  import uim.platform.responsibility.infrastructure;
  import uim.platform.responsibility.presentation;
}
