/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Keystore (in the style of the SAP BTP Keystore service): PKCS#12, JKS,
/// JCEKS and PEM keystores on the account, application and subscription
/// level, sealed files and passwords, key entries with X.509 details and
/// validity monitoring, the lookup of consuming applications (subscription
/// → application → account) and a Password Storage — plus a tenant registry
/// with onboarding, plans and quotas (multi tenancy), notifications, a
/// central search, the built-in JWT login with users and roles (identity
/// and access management) and an audit log.
///
/// Layers (hexagonal / clean architecture):
///   domain → ports → application → persistence / infrastructure → presentation
module uim.platform.keystore;

public {
  import uim.service;
  import uim.service.presentation.odata;
  import uim.service.presentation.cli;
  import uim.platform.keystore.domain;
  import uim.platform.keystore.ports;
  import uim.platform.keystore.application;
  import uim.platform.keystore.persistence;
  import uim.platform.keystore.infrastructure;
  import uim.platform.keystore.presentation;
}
