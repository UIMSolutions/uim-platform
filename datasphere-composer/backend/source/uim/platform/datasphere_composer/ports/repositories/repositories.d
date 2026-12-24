/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.datasphere_composer.ports.repositories.repositories;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

interface IDataProviderRepository : IComposerRepository!(DataProvider, DataProviderId) {
}

/// Data products reference their provider ("providerId").
interface IDataProductRepository : IComposerRepository!(DataProduct, DataProductId) {
}

interface IUnificationRuleRepository : IComposerRepository!(UnificationRule, UnificationRuleId) {
}

/// Source configurations reference their data product ("dataProductId").
interface IDataSourceConfigRepository : IComposerRepository!(DataSourceConfig, DataSourceConfigId) {
}

/// Attribute mappings reference their source configuration ("configId").
interface IAttributeMappingRepository : IComposerRepository!(AttributeMapping, AttributeMappingId) {
}

/// Source records reference their data product ("dataProductId").
interface ISourceRecordRepository : IComposerRepository!(SourceRecord, SourceRecordId) {
  /// Number of records per data product id (without mapping the records).
  size_t[string] countsByProduct(TenantId t);
  /// The newest creation time of the records (std time; 0 if none).
  long lastChange(TenantId t);
}

interface ICustomerProfileRepository : IComposerRepository!(CustomerProfile, CustomerProfileId) {
  /// Remove every profile of the tenant; returns the count.
  size_t removeAll(TenantId t);
}

interface ICompositionRunRepository : IComposerRepository!(CompositionRun, CompositionRunId) {
  /// Number of runs started at or after since (std time).
  size_t countSince(TenantId t, long since);
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IComposerRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IComposerRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IComposerRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IComposerRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// Metadata of the stored files (content: IFileContentStorage).
interface IStoredFileRepository : IComposerRepository!(StoredFile, StoredFileId) {
  /// Number and total size (bytes) of the files of the tenant.
  long[2] usage(TenantId t);
}

/// All repositories (passed to the interactors as one bundle).
struct ComposerRepositories {
  IDataProviderRepository providers;
  IDataProductRepository products;
  IUnificationRuleRepository rules;
  IDataSourceConfigRepository configs;
  IAttributeMappingRepository mappings;
  ISourceRecordRepository records;
  ICustomerProfileRepository profiles;
  ICompositionRunRepository runs;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
  IStoredFileRepository files;
}
