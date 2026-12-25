/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.application.usecases.manage.audit_log;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Read access to the audit log; entries can neither be changed nor deleted.
class AuditLogUseCase : ResourceUseCase!AuditEntry {
  this(IEntityRepository!AuditEntry repo) {
    super(repo);
  }

  protected override string label() {
    return "Audit entry";
  }

  protected override void prepare(ref AuditEntry next, const AuditEntry previous, UserId by, ref string[] errors) {
    throw new AccessDeniedException("The audit log is read-only");
  }

  protected override void beforeRemove(const AuditEntry entity, UserId by) {
    throw new AccessDeniedException("The audit log is read-only");
  }
}
