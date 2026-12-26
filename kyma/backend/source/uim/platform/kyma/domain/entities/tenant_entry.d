/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A tenant known to the service. The registry itself belongs to the provider
/// tenant; all business data carries the id of its own tenant.
module uim.platform.kyma.domain.entities.tenant_entry;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

struct TenantEntry {
  mixin TenantEntity!TenantEntryId;

  string name;
  TenantStatus status = TenantStatus.active;

  bool isActive() const {
    return !isNull && status == TenantStatus.active;
  }

  TenantId target() const {
    return idOf!TenantId(id.value);
  }
}
