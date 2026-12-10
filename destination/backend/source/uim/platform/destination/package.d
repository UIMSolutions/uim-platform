/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Destination (in the style of the SAP BTP Destination service):
/// destinations to HTTP, RFC, MAIL, LDAP and TCP systems on the internet or
/// on premise (Cloud Connector), with every authentication of SAP BTP,
/// sealed credentials, reusable fragments, keystores and truststores; the
/// lookup of consuming applications with auth tokens (OAuth2 token
/// services), connection checks, import and export in the SAP BTP format —
/// plus a tenant registry with onboarding, plans and quotas (multi
/// tenancy), notifications, a central search, the built-in JWT login with
/// users and roles (identity and access management) and an audit log.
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
