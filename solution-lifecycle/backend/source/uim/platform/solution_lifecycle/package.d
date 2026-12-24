/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Solution Lifecycle service: a no-code platform for web and mobile applications —
/// pages of UI components, data entities, connections to systems, logic flows,
/// project members, an application check and builds — plus a tenant registry
/// with onboarding, plans and quotas (multi tenancy), notifications, a central
/// search, the built-in JWT login with users and roles (identity and access
/// management) and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.solution_lifecycle;

public {
  import uim.platform.solution_lifecycle.base;
  import uim.platform.solution_lifecycle.domain;
  import uim.platform.solution_lifecycle.ports;
  import uim.platform.solution_lifecycle.application;
  import uim.platform.solution_lifecycle.persistence;
  import uim.platform.solution_lifecycle.infrastructure;
  import uim.platform.solution_lifecycle.presentation;
}
