/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// The daily backup of an instance (one policy per instance): window, retention
/// and the result of the last backup.
module uim.platform.postgres.domain.entities.backup_policy;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

struct BackupPolicy {
  mixin TenantEntity!BackupPolicyId;

  ServiceInstanceId instanceId;
  int retentionPeriod = 7; /// days, 1 … 35
  string backupWindow; /// "04:00-05:00" (UTC)
  string backupLocation;
  BackupStatus status = BackupStatus.enabled;
  long lastBackupAt; /// last successful backup (computed)
  long nextBackupAt; /// 0 while disabled (computed)
  string lastError; /// of the last failed backup

  bool isEnabled() const {
    return status != BackupStatus.disabled;
  }

  /// The planned backup is a day late.
  bool isOverdue(long now) const {
    return isEnabled && nextBackupAt > 0 && plusDays(nextBackupAt, 1) < now;
  }

  void validate() const {
    requireId(instanceId.value, "instanceId");
    requireRange(retentionPeriod, 1, 35, "retentionPeriod");
    requireTimeWindow(backupWindow, "backupWindow");
    requireMaxLength(backupLocation, 500, "backupLocation");
    requireMaxLength(lastError, maxDescriptionLength, "lastError");
  }
}

///
unittest {
  BackupPolicy b;
  b.instanceId = ServiceInstanceId("orders");
  b.backupWindow = "04:00-05:00";
  b.validate();
  b.nextBackupAt = plusDays(0, 5);
  assert(!b.isOverdue(plusDays(0, 6)) && b.isOverdue(plusDays(0, 7)));
  b.status = BackupStatus.disabled;
  assert(!b.isOverdue(plusDays(0, 7)));
  b.retentionPeriod = 36;
  assert(failsWith(PostgresErrorKind.invalid, () { b.validate(); }));
}
