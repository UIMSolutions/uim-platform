/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A backup (snapshot) of an instance: requested manually or by the
/// backup schedule of the instance, taken by the housekeeping and kept until
/// it expires (the retention of the instance). A completed backup can be
/// restored into its running instance.
module uim.platform.redis.domain.entities.backup;

import uim.platform.redis;

mixin(ShowModule!());

@safe:

struct Backup {
  mixin TenantEntity!BackupId;

  ServiceInstanceId instanceId;
  BackupKind kind = BackupKind.manual;
  BackupStatus status = BackupStatus.requested;
  string description;
  string message; /// last status message ("Snapshot written", error text)
  long sizeBytes; /// size of the snapshot (completed)
  long keyCount; /// number of keys in the snapshot
  long completedAt;
  long expiresAt; /// completed backups are removed afterwards
  long restoredAt; /// last restore
  string snapshot; /// the keys at completion: JSON array of {key, type, value, ttl} (never in rows)

  bool isCompleted() const {
    return status == BackupStatus.completed;
  }

  bool isOpen() const {
    return status == BackupStatus.requested || status == BackupStatus.running;
  }

  bool isExpiredAt(long now) const {
    return expiresAt > 0 && expiresAt <= now;
  }

  void validate() const {
    requireId(id.value, "backupId");
    if (instanceId.isNull)
      throw RdsException.invalid("error.required", "@field.instanceId");
    requireMaxLength(description, 500, "description");
    requireMaxLength(message, 500, "message");
    requireRange(sizeBytes, 0, long.max, "sizeBytes");
  }
}

///
unittest {
  Backup b;
  b.id = BackupId("b1");
  assert(failsWith(RdsErrorKind.invalid, () { b.validate(); }));
  b.instanceId = ServiceInstanceId("i1");
  b.validate();
  assert(b.isOpen && !b.isCompleted && !b.isExpiredAt(5));
  b.expiresAt = 5;
  assert(b.isExpiredAt(5));
}
