/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintain the engine settings of the instances.
module uim.platform.postgres.application.usecases.configurations;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

class ManageConfigurationsUseCase : MaintainedInteractor!(Configuration, ConfigurationId, ConfigurationInput), IManageConfigurations {
  this(PostgresRepositories repos, IClock clock, IAuditTrail audit, IPostgresUnitOfWork unitOfWork, PostgresPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPostgresRepository!(Configuration, ConfigurationId) store() {
    return repos.configurations;
  }

  protected override string term() {
    return "configuration";
  }

  protected override void fromInput(TenantId t, ref Configuration e, ConfigurationInput i, bool creating, const Caller caller) {
    super.fromInput(t, e, i, creating, caller);
    e.auditLogLevels = normalizeValues!AuditLogLevel(e.auditLogLevels, "auditLogLevels");
  }

  protected override void beforeSave(TenantId t, ref Configuration e, bool creating, const string[] changed,
    const Caller caller) {
    requireSingle(t, e);
    auto instance = instanceOf(t, e.instanceId.value);
    auto plan = planOf(t, instance.planId.value);
    if (e.maxConnections > plan.maxConnections)
      throw PostgresException.ruleViolation("rule.planConnections", plan.name, plan.maxConnections.to!string);
    if (e.sharedBuffersMb > instance.memoryGb * 1024)
      throw PostgresException.ruleViolation("rule.sharedBuffers", instance.name, (instance.memoryGb * 1024).to!string);
  }
}
