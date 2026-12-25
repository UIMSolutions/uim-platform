/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A service plan: the largest instance it allows and what it costs. Every tenant
/// starts with the plans "standard" and "premium" and maintains its own.
module uim.platform.postgres.domain.entities.service_plan;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

struct ServicePlan {
  mixin TenantEntity!ServicePlanId;

  string name;
  string description;
  PlanTier tier = PlanTier.standard;
  int memoryGb = 64; /// largest memory of an instance
  int storageGb = 4096; /// largest storage of an instance
  int maxConnections = 500;
  bool multiAzSupported = true;
  bool available = true; /// offered for new instances
  string pricingUnit;

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireRange(memoryGb, 1, 4096, "memoryGb");
    requireRange(storageGb, 5, 65_536, "storageGb");
    requireRange(maxConnections, 10, 100_000, "maxConnections");
    requireMaxLength(pricingUnit, 100, "pricingUnit");
    if (tier == PlanTier.premium && !multiAzSupported)
      throw PostgresException.ruleViolation("rule.premiumMultiAz", name);
  }
}

///
unittest {
  ServicePlan p;
  p.name = "Standard";
  p.validate();
  p.tier = PlanTier.premium;
  p.multiAzSupported = false;
  assert(failsWith(PostgresErrorKind.ruleViolation, () { p.validate(); }), "premium runs in several zones");
}
