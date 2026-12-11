/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Domain layer: entities (customers, sessions, social identities,
/// consent statements and records, customer activity, identity providers,
/// screen sets, site policies, applications, tenants, users, roles, audit
/// log entries), value types (ids, e-mail, phone, locale, versions,
/// scopes), enumerations, exceptions (with the English and German message
/// catalog) and pure domain services (password rules, consent states,
/// claim mapping, quotas of the plans, roles). No framework or
/// infrastructure dependencies beyond the typed ids of uim.service.
module uim.platform.customer_identity.domain;

public:
  import uim.platform.customer_identity.domain.exceptions;
  import uim.platform.customer_identity.domain.types;
  import uim.platform.customer_identity.domain.enumerations;
  import uim.platform.customer_identity.domain.services;
  import uim.platform.customer_identity.domain.entities;
