/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The aggregates of the service. Every entity is tenant scoped
/// (TenantEntity: tenantId, id, created/updated at/by) and checks its own
/// invariants in validate(); cross-entity rules live in the use cases.
module uim.platform.ui_flexibility.domain.entities;

public {
  import uim.platform.ui_flexibility.domain.entities.application;
  import uim.platform.ui_flexibility.domain.entities.change;
  import uim.platform.ui_flexibility.domain.entities.variant;
  import uim.platform.ui_flexibility.domain.entities.flex_version;
  import uim.platform.ui_flexibility.domain.entities.personalization;
  import uim.platform.ui_flexibility.domain.entities.role;
  import uim.platform.ui_flexibility.domain.entities.user_account;
  import uim.platform.ui_flexibility.domain.entities.log_entry;
}
