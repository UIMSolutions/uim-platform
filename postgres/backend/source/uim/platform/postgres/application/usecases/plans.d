/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintain the service plans of a tenant.
module uim.platform.postgres.application.usecases.plans;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

class ManagePlansUseCase : MaintainedInteractor!(ServicePlan, ServicePlanId, PlanInput), IManagePlans {
  this(PostgresRepositories repos, IClock clock, IAuditTrail audit, IPostgresUnitOfWork unitOfWork, PostgresPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPostgresRepository!(ServicePlan, ServicePlanId) store() {
    return repos.plans;
  }

  protected override string term() {
    return "plan";
  }

  protected override string[] immutableAttributes() {
    return null;
  }

  /// A plan may shrink, but not below the instances that use it.
  protected override void beforeSave(TenantId t, ref ServicePlan e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.plans.findAll(t), e, "plan");
    if (creating)
      return;
    foreach (i; repos.instances.findByReference(t, "planId", e.id.value)) {
      auto connections = 0;
      foreach (c; repos.configurations.findByReference(t, "instanceId", i.id.value))
        connections = max(connections, c.maxConnections);
      if (i.memoryGb > e.memoryGb || i.storageGb > e.storageGb || (i.multiAz && !e.multiAzSupported)
        || connections > e.maxConnections)
        throw PostgresException.ruleViolation("rule.planTooSmall", e.name, i.name);
    }
  }

  protected override Json beforeRemove(TenantId t, const ServicePlan e, const Caller caller) {
    auto used = repos.instances.countByReference(t, "planId", e.id.value);
    if (used > 0)
      throw PostgresException.ruleViolation("rule.planInUse", e.name, used.to!string);
    return Json.emptyObject;
  }

  void ensureDefaultPlans(TenantId t) {
    if (repos.plans.countAll(t) > 0)
      return;
    PlanInput standard;
    standard.name = "Standard";
    standard.description = "For development and most applications";
    standard.multiAzSupported = false;
    standard.pricingUnit = "GB memory / hour";
    create(createCommand(t, Caller.system(systemActor), "standard", standard));
    PlanInput premium;
    premium.name = "Premium";
    premium.description = "High availability in several zones, up to 512 GB memory";
    premium.tier = "premium";
    premium.memoryGb = 512;
    premium.storageGb = 16_384;
    premium.maxConnections = 5000;
    premium.pricingUnit = "GB memory / hour";
    create(createCommand(t, Caller.system(systemActor), "premium", premium));
  }
}
