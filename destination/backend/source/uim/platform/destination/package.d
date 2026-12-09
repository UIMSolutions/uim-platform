/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Destination (in the style of SAP Destination on SAP BTP): development
/// projects scaffolded from templates, cloud dev spaces, CI/CD pipelines with
/// build jobs, deployments to Cloud Foundry, Kyma or ABAP Cloud (production
/// releases need a second person), BTP service bindings and Joule AI code
/// generation — plus a tenant registry with onboarding, plans and quotas
/// (multi tenancy), notifications, a central search, the built-in JWT login
/// with users and roles (identity and access management) and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.destination;

public {
  import uim.service;
  import uim.service.presentation.odata;
  import uim.service.presentation.cli;
  import uim.platform.destination.domain;
  import uim.platform.destination.ports;
  import uim.platform.destination.application;
  import uim.platform.destination.persistence;
  import uim.platform.destination.infrastructure;
  import uim.platform.destination.presentation;
}
