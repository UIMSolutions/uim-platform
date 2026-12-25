/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// PostgreSQL Hyperscaler Option service: the service plans and PostgreSQL
/// instances of the tenants of the platform and what belongs to them —
/// bindings, engine settings, backup policies, database users, extensions and
/// maintenance windows; plus a tenant registry with onboarding, plans and
/// quotas (multi tenancy), notifications, a central search, the built-in JWT
/// login with users and roles (identity and access management) and an audit
/// log. The service manages the metadata; it does not call a hyperscaler.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.postgres;

public {
  import uim.platform.postgres.base;
  import uim.platform.postgres.domain;
  import uim.platform.postgres.ports;
  import uim.platform.postgres.application;
  import uim.platform.postgres.persistence;
  import uim.platform.postgres.infrastructure;
  import uim.platform.postgres.presentation;
}
