/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.domain.entities.tenant_entry;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Limits of a tenant; 0 = unlimited.
struct TenantQuota {
  int applications;
  int devices;
  int users;

  static TenantQuota ofPlan(TenantPlan plan) pure nothrow {
    final switch (plan) {
    case TenantPlan.free:
      return TenantQuota(3, 25, 5);
    case TenantPlan.standard:
      return TenantQuota(20, 1000, 50);
    case TenantPlan.enterprise:
      return TenantQuota(0, 0, 0);
    }
  }

  /// True if one more object is not allowed.
  static bool exhausted(int limit, size_t used) pure nothrow {
    return limit > 0 && used >= limit;
  }
}

/// A customer (subscriber) of the service. Entries are kept in the provider
/// tenant; the id is the tenant id used by all other entities.
struct TenantEntry {
  mixin TenantEntity!(TenantEntryId);

  string name;
  string contactEmail;
  TenantPlan plan = TenantPlan.standard;
  TenantStatus status = TenantStatus.active;
  int maxApplications; /// 0 = limit of the plan
  int maxDevices;
  int maxUsers;
  @writeOnly string adminUser; /// first administrator (onboarding only)
  @writeOnly string adminPassword;

  TenantQuota quota() const {
    auto q = TenantQuota.ofPlan(plan);
    if (maxApplications > 0)
      q.applications = maxApplications;
    if (maxDevices > 0)
      q.devices = maxDevices;
    if (maxUsers > 0)
      q.users = maxUsers;
    return q;
  }
}

///
unittest {
  TenantEntry e;
  e.plan = TenantPlan.free;
  e.maxDevices = 100;
  assert(e.quota == TenantQuota(3, 100, 5));
  assert(TenantQuota.exhausted(3, 3) && !TenantQuota.exhausted(3, 2) && !TenantQuota.exhausted(0, 9999));
}
