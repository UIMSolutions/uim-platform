/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.solution_lifecycle.ports.repositories.repositories;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// Situations and rules reference their template ("situationTemplateId").
interface ISituationTemplateRepository : ISolutionLifecycleRepository!(SituationTemplate, SituationTemplateId) {
}

interface ISituationRepository : ISolutionLifecycleRepository!(Situation, SituationId) {
  /// Number of situations of a template that are not closed.
  size_t countOpen(TenantId t, SituationTemplateId template_);
}

interface ISituationActionRepository : ISolutionLifecycleRepository!(SituationAction, SituationActionId) {
}

/// Rules also reference their action ("actionId").
interface IAutomationRuleRepository : ISolutionLifecycleRepository!(AutomationRule, AutomationRuleId) {
  /// Number of active rules of the tenant (quota).
  size_t countActive(TenantId t);
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : ISolutionLifecycleRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : ISolutionLifecycleRepository!(Role, RoleId) {
}

interface IUserAccountRepository : ISolutionLifecycleRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : ISolutionLifecycleRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// Metadata of the stored files.
interface IStoredFileRepository : ISolutionLifecycleRepository!(StoredFile, StoredFileId) {
  /// Sum of the sizes of the tenant's files (quota).
  long totalBytes(TenantId t);
}

/// All repositories (passed to the interactors as one bundle).
struct SolutionLifecycleRepositories {
  ISituationTemplateRepository templates;
  ISituationRepository situations;
  ISituationActionRepository actions;
  IAutomationRuleRepository rules;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
  IStoredFileRepository files;
}
