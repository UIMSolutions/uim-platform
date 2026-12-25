/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the PostgreSQL resources. Reading needs Read. Creating,
/// changing and deleting needs Manage; the operations of the daily work
/// (instances on and off, backups, maintenance, extensions, locks) need Operate.
module uim.platform.postgres.ports.usecases.postgres;

import uim.platform.postgres;

mixin(ShowModule!());

@safe:

/// Service plans. One used by instances cannot be deleted or shrink below them.
interface IManagePlans : IManageResource!(ServicePlan, ServicePlanId, PlanInput) {
  /// Create the plans "standard" and "premium" in a tenant without plans.
  void ensureDefaultPlans(TenantId t);
}

/// Instances: names are unique per tenant; limits of the service plan, quota of
/// the tenant. The storage does not shrink, the engine is not downgraded. An
/// instance is not deleted while applications are bound to it; everything else
/// in it goes with it.
interface IManageInstances : IManageResource!(ServiceInstance, ServiceInstanceId, InstanceInput) {
  /// → active with its endpoint ("" keeps the stored host) (Manage).
  ServiceInstance activate(TenantId t, ServiceInstanceId id, string host, const Caller caller);
  /// stopped → active (Operate).
  ServiceInstance start(TenantId t, ServiceInstanceId id, const Caller caller);
  /// active → stopped (Operate).
  ServiceInstance stop(TenantId t, ServiceInstanceId id, const Caller caller);
}

/// Bindings of applications to active instances; quota of the tenant.
interface IManageBindings : IManageResource!(ServiceBinding, ServiceBindingId, BindingInput) {
  /// → revoked, for good (Manage).
  ServiceBinding revoke(TenantId t, ServiceBindingId id, const Caller caller);
}

/// Engine settings, one per instance, within the limits of its plan and memory.
interface IManageConfigurations : IManageResource!(Configuration, ConfigurationId, ConfigurationInput) {
}

/// Backup policies, one per instance.
interface IManageBackupPolicies : IManageResource!(BackupPolicy, BackupPolicyId, BackupPolicyInput) {
  /// Record a backup of the active instance: succeeded, or failed with a reason (Operate).
  BackupPolicy run(TenantId t, BackupPolicyId id, string errorMessage, const Caller caller);
}

/// Users inside the instances; names are unique per instance.
interface IManageDatabaseUsers : IManageResource!(DatabaseUser, DatabaseUserId, DatabaseUserInput) {
  /// → locked (Operate).
  DatabaseUser lock(TenantId t, DatabaseUserId id, const Caller caller);
  /// → active (Operate).
  DatabaseUser unlock(TenantId t, DatabaseUserId id, const Caller caller);
}

/// Extensions; one entry per extension and instance.
interface IManageExtensions : IManageResource!(DatabaseExtension, DatabaseExtensionId, ExtensionInput) {
  /// → enabled; the instance must be active (Operate).
  DatabaseExtension enable(TenantId t, DatabaseExtensionId id, const Caller caller);
  /// → disabled; the instance must be active (Operate).
  DatabaseExtension disable(TenantId t, DatabaseExtensionId id, const Caller caller);
}

/// Weekly maintenance, one window per instance.
interface IManageMaintenanceWindows : IManageResource!(MaintenanceWindow, MaintenanceWindowId, MaintenanceWindowInput) {
  /// → in progress; the instance must be active (Operate).
  MaintenanceWindow start(TenantId t, MaintenanceWindowId id, const Caller caller);
  /// → completed; plans the next one (Operate).
  MaintenanceWindow complete(TenantId t, MaintenanceWindowId id, const Caller caller);
}

/// The tenant registry (Admin of the provider tenant). Creating an entry
/// onboards the tenant (built-in roles, default plans, its administrator);
/// deleting one offboards it (all its data is removed).
interface IManageTenants : IManageResource!(TenantEntry, TenantEntryId, TenantInput) {
  /// The entry of a tenant (TenantEntry.init if it is not registered).
  TenantEntry entryOf(TenantId t);
  /// Is the tenant usable (not suspended)?
  bool isActive(TenantId t);
  /// The quotas of a tenant (unregistered: unlimited).
  TenantQuota quotaOf(TenantId t);
  /// Active registered tenants (worker).
  string[] activeTenants();
  /// The provider tenant.
  TenantId provider();
}

/// Periodic work of a tenant.
interface IHousekeeping {
  /// End the bindings past their expiry, remove ended bindings and audit log
  /// entries beyond their retention, plan missed maintenance anew.
  HousekeepingResult run(TenantId t, UserId actor);
}
