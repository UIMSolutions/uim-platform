/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Use cases of the composition model and of the platform around it.
///
/// Reading needs Read. Maintaining providers, data products, rules,
/// configurations, mappings and records needs Configure; checking and
/// running a composition Compose; deleting runs and profiles Configure.
/// Admin may do everything.
module uim.platform.datasphere_composer.ports.usecases.composer;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// Data providers: names unique per tenant; a provider with data products cannot be deleted.
interface IManageProviders : IManageResource!(DataProvider, DataProviderId, ProviderInput) {
}

/// Data products: names unique per provider; quota of the plan. Deleting one
/// deletes its source configuration, mappings and records.
interface IManageProducts : IManageResource!(DataProduct, DataProductId, ProductInput) {
}

/// Unification rules: names unique per tenant.
interface IManageRules : IManageResource!(UnificationRule, UnificationRuleId, RuleInput) {
}

/// Source configurations: one per data product. Deleting one deletes its mappings.
interface IManageConfigs : IManageResource!(DataSourceConfig, DataSourceConfigId, ConfigInput) {
}

/// Attribute mappings of a source configuration.
interface IManageMappings : IManageResource!(AttributeMapping, AttributeMappingId, MappingInput) {
}

/// Source records of data products.
interface IManageRecords : IManageResource!(SourceRecord, SourceRecordId, RecordInput) {
  /// Ingest many records of one data product at once (Configure).
  IngestResult ingest(IngestRequest r);
  /// Number of records per data product id.
  size_t[string] countsByProduct(TenantId t);
}

/// The check and the runs of the composition.
interface ICompose {
  /// The findings of the configuration, errors first (Read).
  Finding[] check(TenantId t, string[] dataProductIds, const Caller caller);
  /// Check, map, match and merge (Compose); a failed run is an answer, not
  /// an exception. A successful run replaces the customer profiles.
  CompositionRun start(StartRunRequest r);
  CompositionRun get(TenantId t, CompositionRunId id, const Caller caller);
  /// Newest first.
  CompositionRun[] list(TenantId t, const Caller caller);
  /// Delete a run (Configure); the profiles stay.
  void remove(TenantId t, CompositionRunId id, const Caller caller);
}

/// The customer profiles composed by the last successful run.
interface IProfiles {
  CustomerProfile get(TenantId t, CustomerProfileId id, const Caller caller);
  CustomerProfile[] list(TenantId t, const Caller caller);
  /// Delete one (Configure); the next run composes it again.
  void remove(TenantId t, CustomerProfileId id, const Caller caller);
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
  /// Purge old runs (not the last successful one) and the audit log beyond their retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
