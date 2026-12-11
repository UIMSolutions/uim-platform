/// Quotas of the tenant plans (multi tenancy). 0 means unlimited.
module uim.platform.customer_identity.domain.services.quotas;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct TenantQuota {
  long customers;
  long identityProviders;
  long applications; /// service accounts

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
    return TenantQuota(1000, 2, 2);
  case TenantPlan.standard:
    return TenantQuota(100_000, 20, 20);
  case TenantPlan.enterprise:
    return TenantQuota(0, 0, 0);
  }
}

///
unittest {
  assert(planQuota(TenantPlan.free).customers == 1000 && planQuota(TenantPlan.enterprise).customers == 0);
  assert(TenantQuota.exceeded(3, 3) && !TenantQuota.exceeded(3, 2) && !TenantQuota.exceeded(0, 1000));
  assert(TenantQuota.nearlyExhausted(10, 8) && !TenantQuota.nearlyExhausted(10, 7) && !TenantQuota.nearlyExhausted(0, 9));
}
