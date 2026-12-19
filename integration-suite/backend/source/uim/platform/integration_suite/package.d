/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Integration Suite (in the style of SAP Integration Suite on SAP BTP):
/// integration packages with integration flows and message mappings, a
/// simulated runtime (deploy, process messages, message monitor with retry
/// and cancel), API management (API proxies and products with a
/// lifecycle), an event mesh (queues, topic subscriptions, dead message
/// queues) and trading partners for B2B; webhooks report the events. Plus
/// a tenant registry with onboarding, plans and quotas (multi tenancy),
/// notifications, a central search, the built-in JWT login with users and
/// roles (identity and access management), service accounts for
/// integrating systems and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.integration_suite;

public {
  import uim.service;
  import uim.service.presentation.odata;
  import uim.service.presentation.cli;
  import uim.platform.integration_suite.domain;
  import uim.platform.integration_suite.ports;
  import uim.platform.integration_suite.application;
  import uim.platform.integration_suite.persistence;
  import uim.platform.integration_suite.infrastructure;
  import uim.platform.integration_suite.presentation;
}
