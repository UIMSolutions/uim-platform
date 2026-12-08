/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Logistics Management Service (SAP BTP Logistics Management style):
/// master data (carriers with their transport modes, locations of the
/// logistics network), transportation (freight orders from an origin to a
/// destination by a carrier, shipments), deliveries with their items and the
/// warehouse (warehouse orders with picking, packing, put-away, transfer and
/// counting tasks) — each document with its status network — plus the
/// built-in JWT login with users and roles (identity and access management)
/// and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.logistic_management;

public {
  import uim.service;
  import uim.service.presentation.odata;
  import uim.service.presentation.cli;
  import uim.platform.logistic_management.domain;
  import uim.platform.logistic_management.ports;
  import uim.platform.logistic_management.application;
  import uim.platform.logistic_management.persistence;
  import uim.platform.logistic_management.infrastructure;
  import uim.platform.logistic_management.presentation;
}
