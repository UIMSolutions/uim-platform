/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the automation (catalogs, commands, input sets,
/// executions, schedules, triggers, service accounts), the tenant
/// registry and the housekeeping.
module uim.platform.automation_pilot.ports.usecases.automation;

import uim.platform.automation_pilot;

mixin(ShowModule!());

@safe:

/// Catalogs (write: Design). Built-in catalogs cannot be changed; catalogs
/// with commands cannot be deleted.
interface IManageCatalogs : IManageResource!(Catalog, CatalogId, CatalogInput) {
  /// Add the built-in catalogs and commands that are missing (Configure);
  /// returns the number of commands added.
  size_t loadBuiltIn(TenantId t, const Caller caller);
  /// The catalog with its commands as a content document (Design).
  Json exportCatalog(TenantId t, CatalogId id, const Caller caller);
  /// Create or replace a catalog and its commands from a content document
  /// (Design); returns the catalog.
  Catalog importCatalog(TenantId t, Json content, const Caller caller);
}

/// Commands (write: Design). Built-in commands cannot be changed (copy
/// them); commands used by input sets, schedules or triggers cannot be
/// deleted.
interface IManageCommands : IManageResource!(Command, CommandId, CommandInput) {
  /// A changeable copy of a command (also of a built-in one).
  Command copy(TenantId t, CommandId id, string newId, string catalogId, const Caller caller);
}

/// Input sets (write: Design); sensitive values are masked when read.
interface IManageInputSets : IManageResource!(InputSet, InputSetId, InputSetInput) {
}

/// Executions (read: Read; execute, decide, cancel, retry: Execute;
/// delete finished ones: Configure).
interface IManageExecutions {
  Execution get(TenantId t, ExecutionId id, const Caller caller);
  Execution[] list(TenantId t, const Caller caller);
  Execution execute(ExecuteCommand c);
  /// Approve or reject the waiting step (four eyes: not the starter).
  Execution decide(TenantId t, ExecutionId id, string decision, string note, const Caller caller);
  Execution cancel(TenantId t, ExecutionId id, string note, const Caller caller);
  /// A new execution with the input of a failed, cancelled or timed out one.
  Execution retry(TenantId t, ExecutionId id, const Caller caller);
  void remove(TenantId t, ExecutionId id, const Caller caller);
  /// Publish an event (Execute): every matching trigger starts its command.
  Execution[] publish(TenantId t, AutomationEvent e, const Caller caller);
}

/// Schedules (write: Design; pause and resume: Execute).
interface IManageSchedules : IManageResource!(Schedule, ScheduleId, ScheduleInput) {
  Schedule pause(TenantId t, ScheduleId id, const Caller caller);
  Schedule resume(TenantId t, ScheduleId id, const Caller caller);
}

/// Triggers (write: Design).
interface IManageTriggers : IManageResource!(Trigger, TriggerId, TriggerInput) {
}

/// Service accounts (Configure). The secret is returned once by
/// rotateSecret (also right after the creation).
interface IManageAccounts : IManageResource!(ServiceAccount, ServiceAccountId, AccountInput) {
  /// A new secret (the old one stops working); returns the plain secret.
  string rotateSecret(TenantId t, ServiceAccountId id, const Caller caller);
  /// Check client credentials and issue a token (throws unauthorized).
  IssuedToken authenticate(TenantId t, string clientId, string clientSecret);
}

/// The tenant registry (Admin of the provider tenant). Creating an entry
/// onboards the tenant (built-in roles, its administrator); deleting one
/// offboards it (all its data is removed).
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
  /// Time out executions beyond their deadline, run the due schedules,
  /// purge finished executions and audit log entries beyond their retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
