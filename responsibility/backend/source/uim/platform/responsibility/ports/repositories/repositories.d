/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.responsibility.ports.repositories.repositories;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

interface ITeamCategoryRepository : IRspRepository!(TeamCategory, TeamCategoryId) {
}

interface ITeamTypeRepository : IRspRepository!(TeamType, TeamTypeId) {
}

interface ITeamRepository : IRspRepository!(Team, TeamId) {
}

interface ITeamMemberRepository : IRspRepository!(TeamMember, TeamMemberId) {
}

interface IMemberFunctionRepository : IRspRepository!(MemberFunction, MemberFunctionId) {
}

interface IResponsibilityContextRepository : IRspRepository!(ResponsibilityContext, ResponsibilityContextId) {
}

interface IResponsibilityRuleRepository : IRspRepository!(ResponsibilityRule, ResponsibilityRuleId) {
}

interface IResponsibilityDefinitionRepository : IRspRepository!(ResponsibilityDefinition, ResponsibilityDefinitionId) {
}

interface IRoleRepository : IRspRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IRspRepository!(UserAccount, UserAccountId) {
}

/// Repositories with a retention (entries created before a cut-off).
interface IRetentionRepository(TEntity, TId) : IRspRepository!(TEntity, TId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
}

interface IDeterminationLogRepository : IRetentionRepository!(DeterminationLog, DeterminationLogId) {
  /// Number of determinations created at or after since (optionally the unsuccessful ones only).
  size_t countSince(TenantId t, long since, bool failedOnly = false);
}

interface ILogEntryRepository : IRetentionRepository!(LogEntry, LogEntryId) {
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
}

/// All repositories (passed to the interactors as one bundle).
struct RspRepositories {
  ITeamCategoryRepository categories;
  ITeamTypeRepository teamTypes;
  ITeamRepository teams;
  ITeamMemberRepository members;
  IMemberFunctionRepository functions;
  IResponsibilityContextRepository contexts;
  IResponsibilityRuleRepository rules;
  IResponsibilityDefinitionRepository definitions;
  IRoleRepository roles;
  IUserAccountRepository users;
  IDeterminationLogRepository determinations;
  ILogEntryRepository logs;
}
