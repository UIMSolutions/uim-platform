/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintain the backup policies and record backups.
module uim.platform.postgres.application.usecases.backup_policies;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

class ManageBackupPoliciesUseCase : LifecycleInteractor!(BackupPolicy, BackupPolicyId, BackupPolicyInput), IManageBackupPolicies {
  this(PostgresRepositories repos, IClock clock, IAuditTrail audit, IPostgresUnitOfWork unitOfWork, PostgresPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPostgresRepository!(BackupPolicy, BackupPolicyId) store() {
    return repos.backupPolicies;
  }

  protected override string term() {
    return "backupPolicy";
  }

  protected override void entering(TenantId t, ref BackupPolicy e, BackupStatus to) {
    final switch (to) {
    case BackupStatus.running:
      activeInstanceOf(t, e.instanceId.value);
      return;
    case BackupStatus.succeeded:
      e.lastBackupAt = now;
      e.lastError = "";
      break;
    case BackupStatus.disabled:
      e.nextBackupAt = 0;
      return;
    case BackupStatus.enabled:
    case BackupStatus.failed:
      break;
    }
    e.nextBackupAt = nextDaily(now, e.backupWindow);
  }

  protected override void beforeSave(TenantId t, ref BackupPolicy e, bool creating, const string[] changed,
    const Caller caller) {
    requireSingle(t, e);
    if (creating || (changed.canFind("backupWindow") && e.isEnabled))
      e.nextBackupAt = nextDaily(now, e.backupWindow);
  }

  BackupPolicy run(TenantId t, BackupPolicyId id, string errorMessage, const Caller caller) {
    caller.require(operateScope);
    auto e = get(t, id, caller);
    auto from = e.status;
    if (e.status != BackupStatus.running)
      enter(t, e, BackupStatus.running);
    auto error = errorMessage.strip;
    enter(t, e, error.length ? BackupStatus.failed : BackupStatus.succeeded);
    e.lastError = error;
    return saveOperation(t, e, from, error.length ? "failed" : "succeeded", caller);
  }
}
