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
module uim.platform.analytics;

public {
  import uim.platform.analytics.base;
  import uim.platform.analytics.domain;
  import uim.platform.analytics.ports;
  import uim.platform.analytics.application;
  import uim.platform.analytics.persistence;
  import uim.platform.analytics.infrastructure;
  import uim.platform.analytics.presentation;
}
