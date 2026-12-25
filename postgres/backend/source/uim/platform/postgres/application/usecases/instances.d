/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Maintain, activate, start and stop the PostgreSQL instances of a tenant.
module uim.platform.postgres.application.usecases.instances;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

class ManageInstancesUseCase : LifecycleInteractor!(ServiceInstance, ServiceInstanceId, InstanceInput), IManageInstances {
  this(PostgresRepositories repos, IClock clock, IAuditTrail audit, IPostgresUnitOfWork unitOfWork, PostgresPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IPostgresRepository!(ServiceInstance, ServiceInstanceId) store() {
    return repos.instances;
  }

  protected override string term() {
    return "instance";
  }

  /// An instance does not move.
  protected override string[] immutableAttributes() {
    return ["hyperscaler", "region"];
  }

  protected override void entering(TenantId t, ref ServiceInstance e, InstanceStatus to) {
    if (to == InstanceStatus.active && e.provisionedAt == 0)
      e.provisionedAt = now;
  }

  protected override void beforeSave(TenantId t, ref ServiceInstance e, bool creating, const string[] changed,
    const Caller caller) {
    requireUniqueName(repos.instances.findAll(t), e, "instance");
    auto plan = planOf(t, e.planId.value);
    if (changed.canFind("planId") || creating)
      if (!plan.available)
        throw PostgresException.ruleViolation("rule.planUnavailable", plan.name);
    requireWithinPlan(t, e, plan);
    if (creating) {
      auto q = tenantQuotaOf(t);
      if (TenantQuota.exceeded(q.instances, repos.instances.countAll(t)))
        throw PostgresException.ruleViolation("rule.quotaInstances", t.value, q.instances.to!string);
      return;
    }
    auto stored = repos.instances.findById(t, e.id);
    if (domainEnumIndex(e.engineVersion) < domainEnumIndex(stored.engineVersion))
      throw PostgresException.ruleViolation("rule.versionDowngrade", e.name, cast(string) stored.engineVersion);
    if (e.storageGb < stored.storageGb)
      throw PostgresException.ruleViolation("rule.storageShrink", e.name, stored.storageGb.to!string);
    foreach (c; repos.configurations.findByReference(t, "instanceId", e.id.value)) {
      if (c.maxConnections > plan.maxConnections)
        throw PostgresException.ruleViolation("rule.planConnections", plan.name, plan.maxConnections.to!string);
      if (c.sharedBuffersMb > e.memoryGb * 1024)
        throw PostgresException.ruleViolation("rule.sharedBuffers", e.name, (e.memoryGb * 1024).to!string);
    }
    if (stored.sslEnabled && !e.sslEnabled) {
      auto secured = repos.bindings.findByReference(t, "instanceId", e.id.value)
        .count!(b => !b.status.isEnded && b.sslMode.needsSsl);
      if (secured > 0)
        throw PostgresException.ruleViolation("rule.sslInUse", e.name, secured.to!string);
    }
  }

  private void requireWithinPlan(TenantId t, const ServiceInstance e, const ServicePlan plan) {
    if (e.memoryGb > plan.memoryGb)
      throw PostgresException.ruleViolation("rule.planMemory", plan.name, plan.memoryGb.to!string);
    if (e.storageGb > plan.storageGb)
      throw PostgresException.ruleViolation("rule.planStorage", plan.name, plan.storageGb.to!string);
    if (e.multiAz && !plan.multiAzSupported)
      throw PostgresException.ruleViolation("rule.planMultiAz", plan.name);
  }

  /// Applications must let go first; everything else goes with the instance.
  protected override Json beforeRemove(TenantId t, const ServiceInstance e, const Caller caller) {
    auto id = e.id.value;
    auto used = repos.bindings.findByReference(t, "instanceId", id).count!(b => b.isActive);
    if (used > 0)
      throw PostgresException.ruleViolation("rule.instanceInUse", e.name, used.to!string);
    auto removed = repos.bindings.removeByReference(t, "instanceId", id)
      + repos.configurations.removeByReference(t, "instanceId", id)
      + repos.backupPolicies.removeByReference(t, "instanceId", id)
      + repos.databaseUsers.removeByReference(t, "instanceId", id)
      + repos.extensions.removeByReference(t, "instanceId", id)
      + repos.maintenanceWindows.removeByReference(t, "instanceId", id);
    return Json(["removed": Json(removed)]);
  }

  ServiceInstance activate(TenantId t, ServiceInstanceId id, string host, const Caller caller) {
    caller.require(manageScope);
    auto e = get(t, id, caller);
    auto from = e.status;
    if (host.strip.length)
      e.host = host.strip;
    enter(t, e, InstanceStatus.active);
    return saveOperation(t, e, from, "activated", caller);
  }

  ServiceInstance start(TenantId t, ServiceInstanceId id, const Caller caller) {
    caller.require(operateScope);
    auto e = get(t, id, caller);
    if (e.status != InstanceStatus.stopped) // the first activation needs Manage
      refuse(e, InstanceStatus.active);
    return switchTo(t, id, InstanceStatus.active, "started", operateScope, caller);
  }

  ServiceInstance stop(TenantId t, ServiceInstanceId id, const Caller caller) {
    return switchTo(t, id, InstanceStatus.stopped, "stopped", operateScope, caller);
  }
}
