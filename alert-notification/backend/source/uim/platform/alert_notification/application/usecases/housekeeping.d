/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Housekeeping of a tenant (worker, CLI, OData action) — the broker side
/// of the service, in one batch:
///
///   1. pending instance operations finish (provisioning / updating →
///      active, deleting → deleted)
///   2. requested backups are taken; running instances with a backup
///      schedule get a scheduled backup when the interval has passed
///   3. completed backups beyond their retention and expired keys are removed
///   4. instances deleted and bindings revoked longer than the deleted
///      retention ago are removed (instances with all their data; 0 keeps them)
///   5. audit log entries beyond the log retention are purged
module uim.platform.alert_notification.application.usecases.housekeeping;

import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

class HousekeepingUseCase : AnsInteractor, IHousekeeping {
  this(AnsRepositories repos, IClock clock, IAuditTrail audit, IAnsUnitOfWork unitOfWork, AnsPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  HousekeepingResult run(TenantId t, UserId actor) {
    HousekeepingResult r;
    auto at = now;
    batch(() {
      completeOperations(t, actor, at, r);
      takeBackups(t, actor, at, r);
      expire(t, actor, at, r);
      removeDeleted(t, actor, at, r);
      r.logEntries = repos.logs.removeBefore(t, plusDays(at, -policy.logRetentionDays));
    });
    if (r.total > 0)
      emit("housekeeping.done", t, actor, t.value, resultJson(r));
    return r;
  }

  protected void completeOperations(TenantId t, UserId actor, long at, ref HousekeepingResult r) {
    foreach (i; repos.instances.findAll(t)) {
      if (!i.isPending)
        continue;
      auto from = i.status;
      auto to = completedStatus(from);
      i.moveTo(to, at, to == InstanceStatus.deleted ? "Deprovisioned" : "Ready");
      stampUpdated(i, actor, at);
      repos.instances.save(i);
      r.completedOperations++;
      emit("instance." ~ cast(string) to, t, actor, i.id.value, Json([
          "from": Json(cast(string) from), "to": Json(cast(string) to), "automatic": Json(true)
        ]));
    }
  }

  protected void takeBackups(TenantId t, UserId actor, long at, ref HousekeepingResult r) {
    ServiceInstance[string] instances;
    foreach (i; repos.instances.findAll(t))
      instances[i.id.value] = i;
    foreach (b; repos.backups.findAll(t)) {
      if (!b.isOpen)
        continue;
      auto i = instances.get(b.instanceId.value, ServiceInstance.init);
      if (i.isNull || !i.isRunning) {
        b.status = BackupStatus.failed;
        b.message = "Instance not running";
        stampUpdated(b, actor, at);
        repos.backups.save(b);
        emit("backup.failed", t, actor, b.id.value);
        continue;
      }
      completeBackup(repos, b, i, at);
      instances[i.id.value] = i;
      r.backupsTaken++;
      emit("backup.completed", t, actor, b.id.value, Json(["keys": Json(b.keyCount), "automatic": Json(true)]));
    }
    foreach (i; instances.values.sort!((a, b) => a.id.value < b.id.value)) {
      if (!i.backupEnabled || i.status != InstanceStatus.active)
        continue;
      auto since = i.lastBackupAt > 0 ? i.lastBackupAt : i.provisionedAt;
      if (since == 0 || plusSeconds(since, i.backupIntervalHours * 3600) > at)
        continue;
      auto plan = repos.plans.findById(t, i.planId);
      if (plan.isNull || plan.backupRetentionDays == 0)
        continue;
      Backup b;
      stampCreated!(Backup, BackupId)(b, t, actor, newResourceId(), nextTime);
      b.instanceId = i.id;
      b.kind = BackupKind.scheduled;
      b.description = "Scheduled backup";
      completeBackup(repos, b, i, at);
      r.backupsTaken++;
      emit("backup.completed", t, actor, b.id.value, Json(["keys": Json(b.keyCount), "scheduled": Json(true)]));
    }
  }

  protected void expire(TenantId t, UserId actor, long at, ref HousekeepingResult r) {
    foreach (b; repos.backups.findAll(t))
      if (b.isCompleted && b.isExpiredAt(at)) {
        repos.backups.removeById(t, b.id);
        r.expiredBackups++;
      }
    long[string] perInstance;
    foreach (e; repos.cacheEntries.findAll(t))
      if (e.isExpiredAt(at)) {
        repos.cacheEntries.removeById(t, e.id);
        perInstance[e.instanceId.value]++;
        r.expiredKeys++;
      }
    foreach (id, n; perInstance) {
      auto i = repos.instances.findById(t, InstanceId(id));
      if (i.isNull)
        continue;
      i.expiredKeys += n;
      repos.instances.save(i);
    }
  }

  protected void removeDeleted(TenantId t, UserId actor, long at, ref HousekeepingResult r) {
    if (policy.deletedRetentionDays <= 0)
      return;
    auto cutoff = plusDays(at, -policy.deletedRetentionDays);
    foreach (i; repos.instances.findAll(t))
      if (i.isDeleted && i.updatedAt < cutoff) {
        auto data = removeInstanceData(repos, t, i.id);
        repos.instances.removeById(t, i.id);
        r.removedInstances++;
        emit("instance.removed", t, actor, i.id.value, data);
      }
    foreach (b; repos.bindings.findAll(t))
      if (b.status == BindingStatus.revoked && b.revokedAt < cutoff) {
        repos.bindings.removeById(t, b.id);
        r.removedBindings++;
      }
  }
}
