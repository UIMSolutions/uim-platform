/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Advanced event mesh service: event broker services with queues, topics
/// and subscriptions, event schemas, applications and bridges between
/// brokers; messages are published, routed, received, acknowledged,
/// redelivered, dead-lettered and expired — plus a tenant registry with
/// onboarding, plans and quotas (multi tenancy), notifications, a central
/// search, the built-in JWT login with users and roles (identity and access
/// management) and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.event_mesh;

public {
  import uim.platform.event_mesh.base;
  import uim.platform.event_mesh.domain;
  import uim.platform.event_mesh.ports;
  import uim.platform.event_mesh.application;
  import uim.platform.event_mesh.persistence;
  import uim.platform.event_mesh.infrastructure;
  import uim.platform.event_mesh.presentation;
}
