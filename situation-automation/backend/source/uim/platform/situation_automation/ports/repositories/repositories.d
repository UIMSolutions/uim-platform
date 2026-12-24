/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.situation_automation.ports.repositories.repositories;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

/// Situations and rules reference their template ("situationTemplateId").
interface ISituationTemplateRepository : ISituationAutomationRepository!(SituationTemplate, SituationTemplateId) {
}

interface ISituationRepository : ISituationAutomationRepository!(Situation, SituationId) {
  /// Number of situations of a template that are not closed.
  size_t countOpen(TenantId t, SituationTemplateId template_);
}

interface ISituationActionRepository : ISituationAutomationRepository!(SituationAction, SituationActionId) {
}

/// Rules also reference their action ("actionId").
interface IAutomationRuleRepository : ISituationAutomationRepository!(AutomationRule, AutomationRuleId) {
  /// Number of active rules of the tenant (quota).
  size_t countActive(TenantId t);
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : ISituationAutomationRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : ISituationAutomationRepository!(Role, RoleId) {
}

interface IUserAccountRepository : ISituationAutomationRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : ISituationAutomationRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// Metadata of the stored files.
interface IStoredFileRepository : ISituationAutomationRepository!(StoredFile, StoredFileId) {
  /// Sum of the sizes of the tenant's files (quota).
  long totalBytes(TenantId t);
}

/// All repositories (passed to the interactors as one bundle).
struct SituationAutomationRepositories {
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
