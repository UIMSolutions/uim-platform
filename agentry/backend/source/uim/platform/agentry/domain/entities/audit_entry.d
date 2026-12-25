/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.domain.entities.audit_entry;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Who did what, when (createdAt) — security events and every change made
/// through REST or OData.
struct AuditEntry {
  mixin TenantEntity!(AuditEntryId);

  string actor;
  string event; /// e.g. "login.failed", "POST Devices"
  string subject;
  string detail;
  bool success = true;
}
