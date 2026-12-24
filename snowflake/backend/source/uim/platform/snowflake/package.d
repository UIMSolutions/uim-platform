/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Snowflake Connect service: Snowflake accounts provisioned for the tenants of
/// the platform and what lives in them — zero-copy connectors to SAP Business
/// Data Cloud, warehouses, databases, data product shares and roles — and the
/// requests for new accounts; plus a tenant registry with onboarding, plans
/// and quotas (multi tenancy), notifications, a central search, the built-in
/// JWT login with users and roles (identity and access management) and an
/// audit log. The service manages the metadata; it does not call Snowflake.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.snowflake;

public {
  import uim.platform.snowflake.base;
  import uim.platform.snowflake.domain;
  import uim.platform.snowflake.ports;
  import uim.platform.snowflake.application;
  import uim.platform.snowflake.persistence;
  import uim.platform.snowflake.infrastructure;
  import uim.platform.snowflake.presentation;
}
