/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An entry of the tenant registry (multi tenancy). The registry lives in
/// the provider tenant (defaultTenant); its administrators onboard
/// tenants (built-in roles plus the tenant's first administrator; SaaS
/// subscriptions of SAP BTP register themselves without one), change
/// plans and quotas, suspend and offboard them (all data is removed). A
/// tenant's quotas come from its plan unless overridden (> 0); 0 means
/// unlimited. Tenants without an entry (the provider tenant, configured
/// worker tenants) are unlimited.
module uim.platform.customer_identity.domain.entities.tenant_entry;

import uim.platform.customer_identity;

mixin(ShowModule!());

@safe:

struct TenantEntry {
  mixin TenantEntity!TenantEntryId;

  string name;
  string description;
  TenantPlan plan = TenantPlan.standard;
  TenantStatus status = TenantStatus.active;
  string adminUser = "admin"; /// first administrator of the tenant
  string contactEmail;
  TenantOrigin origin = TenantOrigin.manual;
  string subdomain; /// subscriber subdomain (SaaS subscriptions)
  long maxCustomers; /// 0 = plan default
  long maxIdentityProviders;
  long maxApplications;

  bool isActive() const {
    return status == TenantStatus.active;
  }

  /// The effective quotas (plan defaults, overridden by values > 0).
  TenantQuota quota() const {
    auto q = planQuota(plan);
    if (maxCustomers > 0)
      q.customers = maxCustomers;
    if (maxIdentityProviders > 0)
      q.identityProviders = maxIdentityProviders;
    if (maxApplications > 0)
      q.applications = maxApplications;
    return q;
  }

  void validate() const {
    requireId(id.value, "tenant");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 1000, "description");
    requireId(adminUser, "adminUser");
    requireEmail(contactEmail, "contactEmail");
    requireMaxLength(subdomain, 100, "subdomain");
    requireRange(maxCustomers, 0, 100_000_000, "maxCustomers");
    requireRange(maxIdentityProviders, 0, 1000, "maxIdentityProviders");
    requireRange(maxApplications, 0, 1000, "maxApplications");
  }
}

///
unittest {
  TenantEntry t;
  t.id = TenantEntryId("acme");
  t.name = "ACME";
  t.plan = TenantPlan.free;
  t.validate();
  assert(t.quota.customers == 1000 && t.isActive);
  t.maxCustomers = 7;
  assert(t.quota.customers == 7 && t.quota.applications == planQuota(TenantPlan.free).applications);
  t.contactEmail = "x";
  assert(failsWith(CidErrorKind.invalid, () { t.validate(); }));
}
