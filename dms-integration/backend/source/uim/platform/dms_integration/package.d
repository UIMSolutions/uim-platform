/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Analytics service: data connections (SAP Datasphere, HANA, S/4HANA, BW,
/// OData, SQL, files) and analytic content (stories, dashboards, models,
/// planning views, datasets) with the lifecycle draft → published →
/// archived, connection checks and file storage — plus a tenant registry with
/// onboarding, plans and quotas (multi tenancy), notifications, a central
/// search, the built-in JWT login with users and roles (identity and access
/// management) and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.dms_integration;

public {
  import uim.platform.dms_integration.base;
  import uim.platform.dms_integration.domain;
  import uim.platform.dms_integration.ports;
  import uim.platform.dms_integration.application;
  import uim.platform.dms_integration.persistence;
  import uim.platform.dms_integration.infrastructure;
  import uim.platform.dms_integration.presentation;
}
