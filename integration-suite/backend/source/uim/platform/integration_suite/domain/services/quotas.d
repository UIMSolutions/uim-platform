/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Quotas of the tenant plans (multi tenancy). 0 means unlimited.
module uim.platform.integration_suite.domain.services.quotas;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct TenantQuota {
  long flows; /// integration flows
  long messagesPerDay; /// processed messages (test messages, retries, events)
  long apiProxies;

  /// Would one more exceed the limit (0 = unlimited)?
  static bool exceeded(long limit, long used) pure {
    return limit > 0 && used >= limit;
  }

  /// Usage of at least 80 % of a limit.
  static bool nearlyExhausted(long limit, long used) pure {
    return limit > 0 && used * 5 >= limit * 4;
  }
}

/// The default quotas of a plan.
TenantQuota planQuota(TenantPlan plan) pure {
  final switch (plan) {
  case TenantPlan.free:
    return TenantQuota(10, 1_000, 5);
  case TenantPlan.standard:
    return TenantQuota(200, 100_000, 100);
  case TenantPlan.enterprise:
    return TenantQuota(0, 0, 0);
  }
}

///
unittest {
  assert(planQuota(TenantPlan.free).flows == 10 && planQuota(TenantPlan.enterprise).apiProxies == 0);
  assert(TenantQuota.exceeded(3, 3) && !TenantQuota.exceeded(3, 2) && !TenantQuota.exceeded(0, 1000));
  assert(TenantQuota.nearlyExhausted(10, 8) && !TenantQuota.nearlyExhausted(10, 7) && !TenantQuota.nearlyExhausted(0, 9));
}
