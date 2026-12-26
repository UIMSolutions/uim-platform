/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Enforces the quotas of a tenant's plan when instances and bindings are created.
module uim.platform.service_manager.application.services.quota_guard;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

class QuotaGuard {
  protected ITenantEntryRepository tenants;
  protected string providerTenant;

  this(ITenantEntryRepository tenants, string providerTenant) {
    this.tenants = tenants;
    this.providerTenant = providerTenant;
  }

  /// The quotas of a tenant (the provider and unregistered tenants are unlimited).
  TenantQuota quotaOf(TenantId t) {
    auto e = tenants.findById(TenantId(providerTenant), TenantEntryId(t.value));
    return e.isNull ? TenantQuota.init : e.quota;
  }

  /// Throws ruleViolation if one more instance would exceed the plan.
  void requireInstance(TenantId t, size_t used) {
    auto limit = quotaOf(t).instances;
    if (TenantQuota.exceeded(limit, used))
      throw ServiceManagerException.ruleViolation("rule.quotaInstances", t.value, limit.to!string);
  }

  /// Throws ruleViolation if one more binding would exceed the plan.
  void requireBinding(TenantId t, size_t used) {
    auto limit = quotaOf(t).bindings;
    if (TenantQuota.exceeded(limit, used))
      throw ServiceManagerException.ruleViolation("rule.quotaBindings", t.value, limit.to!string);
  }
}
