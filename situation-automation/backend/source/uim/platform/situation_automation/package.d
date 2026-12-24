/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Situation Automation service: a no-code platform for web and mobile applications —
/// pages of UI components, data entities, connections to systems, logic flows,
/// project members, an application check and builds — plus a tenant registry
/// with onboarding, plans and quotas (multi tenancy), notifications, a central
/// search, the built-in JWT login with users and roles (identity and access
/// management) and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.situation_automation;

public {
  import uim.platform.situation_automation.base;
  import uim.platform.situation_automation.domain;
  import uim.platform.situation_automation.ports;
  import uim.platform.situation_automation.application;
  import uim.platform.situation_automation.persistence;
  import uim.platform.situation_automation.infrastructure;
  import uim.platform.situation_automation.presentation;
}
