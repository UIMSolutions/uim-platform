/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// An entry of the tenant registry (multi tenancy). The registry lives in
/// the provider tenant (defaultTenant); its administrators onboard
/// tenants (built-in roles plus the tenant's first administrator), change
/// plans and quotas, suspend and offboard them (all data is removed). A
/// tenant's quotas come from its plan unless overridden (> 0); 0 means
/// unlimited. Tenants without an entry (the provider tenant, configured
/// worker tenants) are unlimited.
module uim.platform.destination.domain.entities.tenant_entry;

import uim.platform.destination;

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
  long maxDestinations; /// 0 = plan default
  long maxCertificates;
  long maxFragments;

  bool isActive() const {
    return status == TenantStatus.active;
  }

  /// The effective quotas (plan defaults, overridden by values > 0).
  TenantQuota quota() const {
    auto q = planQuota(plan);
    if (maxDestinations > 0)
      q.destinations = maxDestinations;
    if (maxCertificates > 0)
      q.certificates = maxCertificates;
    if (maxFragments > 0)
      q.fragments = maxFragments;
    return q;
  }

  void validate() const {
    requireId(id.value, "tenant");
    requireText(name, "name");
    requireMaxLength(name, 100, "name");
    requireMaxLength(description, 1000, "description");
    requireId(adminUser, "adminUser");
    requireEmail(contactEmail, "contactEmail");
    requireRange(maxDestinations, 0, 1_000_000, "maxDestinations");
    requireRange(maxCertificates, 0, 1_000_000, "maxCertificates");
    requireRange(maxFragments, 0, 1_000_000, "maxFragments");
  }
}

///
unittest {
  TenantEntry t;
  t.id = TenantEntryId("acme");
  t.name = "ACME";
  t.plan = TenantPlan.free;
  t.validate();
  assert(t.quota.destinations == 10 && t.isActive);
  t.maxDestinations = 7;
  assert(t.quota.destinations == 7 && t.quota.certificates == planQuota(TenantPlan.free).certificates);
  t.contactEmail = "x";
  assert(failsWith(DstErrorKind.invalid, () { t.validate(); }));
}
