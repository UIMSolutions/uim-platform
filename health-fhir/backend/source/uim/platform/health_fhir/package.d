/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Health FHIR service: HL7 FHIR R4 patients, encounters, conditions,
/// observations, medication requests, practitioners, organizations and
/// medications — as typed attributes (OData, REST, Fiori, CLI) and as complete
/// FHIR documents (/fhir/R4) — plus a tenant registry with plans and quotas,
/// users, roles, notifications, central search and an audit log.
///
/// Layers (dependencies point inwards):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.health_fhir;

public {
  import uim.platform.health_fhir.base;
  import uim.platform.health_fhir.domain;
  import uim.platform.health_fhir.ports;
  import uim.platform.health_fhir.application;
  import uim.platform.health_fhir.persistence;
  import uim.platform.health_fhir.infrastructure;
  import uim.platform.health_fhir.presentation;
}
