/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// KPIs of a tenant (overview page, CLI "stats").
module uim.platform.alert_notification.application.services.statistics;

import std.traits : FieldNameTuple;
import uim.platform.alert_notification;

mixin(ShowModule!());

@safe:

/// The numeric members of AnsStatistics (OData properties, KPI names).
string[] statisticNames() {
  string[] names;
  static foreach (name; FieldNameTuple!AnsStatistics)
    static if (name != "tenantId")
      names ~= name;
  return names;
}

class AnsStatisticsService : IAnsStatisticsService {
  protected AnsRepositories repos;
  protected IClock clock;

  this(AnsRepositories repos, IClock clock) {
    this.repos = repos;
    this.clock = clock;
  }

  AnsStatistics compute(TenantId t) {
    AnsStatistics s;
    s.tenantId = t;
    auto now = clock.now;
    auto since = plusDays(now, -1);
    auto soon = plusDays(now, 7);
    foreach (p; repos.plans.findAll(t)) {
      s.plans++;
      if (p.isAvailable)
        s.availablePlans++;
    }
    long hits, misses;
    foreach (i; repos.instances.findAll(t)) {
      if (i.isDeleted)
        continue;
      s.instances++;
      s.provisionedMemoryMb += i.memoryMb;
      if (i.status == InstanceStatus.active)
        s.activeInstances++;
      else if (i.isPending)
        s.pendingInstances++;
      else if (i.status == InstanceStatus.stopped)
        s.stoppedInstances++;
      else if (i.status == InstanceStatus.failed)
        s.failedInstances++;
      hits += i.hits;
      misses += i.misses;
      s.evictedKeys += i.evictedKeys;
      s.expiredKeys += i.expiredKeys;
    }
    s.hitRatePercent = hits + misses > 0 ? hits * 100 / (hits + misses) : 0;
    foreach (b; repos.bindings.findAll(t)) {
      s.bindings++;
      if (b.isUsableAt(now)) {
        s.activeBindings++;
        if (b.expiresAt > 0 && b.expiresAt <= soon)
          s.expiringBindings++;
      }
    }
    s.accessRules = repos.accessRules.countAll(t);
    long used;
    foreach (e; repos.cacheEntries.findAll(t))
      if (!e.isExpiredAt(now)) {
        s.cacheEntries++;
        used += e.sizeBytes;
      }
    s.usedMemoryKb = (used + 1023) / 1024;
    foreach (b; repos.backups.findAll(t)) {
      s.backups++;
      if (b.isCompleted)
        s.completedBackups++;
      if (b.status == BackupStatus.failed)
        s.failedBackups++;
    }
    auto users = repos.users.findAll(t);
    s.users = users.length;
    s.lockedUsers = users.count!(u => u.isLockedAt(now));
    s.roles = repos.roles.countAll(t);
    s.logEntriesLast24h = repos.logs.countSince(t, since);
    s.warningsLast24h = repos.logs.countSince(t, since, true);
    return s;
  }
}

///
unittest {
  assert(statisticNames.length == 25 && statisticNames[0] == "plans");
}
