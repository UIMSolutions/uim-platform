/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the organization (categories, team types, teams,
/// members, functions), of the responsibilities (contexts, rules,
/// definitions), of the agent determination and of the housekeeping.
module uim.platform.responsibility.ports.usecases.responsibility;

import uim.platform.responsibility;

mixin(ShowModule!());

@safe:

interface IManageCategories : IManageResource!(TeamCategory, TeamCategoryId, CategoryInput) {
}

interface IManageTeamTypes : IManageResource!(TeamType, TeamTypeId, TeamTypeInput) {
}

interface IManageTeams : IManageResource!(Team, TeamId, TeamInput) {
  /// active ⇄ inactive → archived (Maintain).
  Team setStatus(TenantId t, TeamId id, string status, const Caller caller);
}

interface IManageMembers : IManageResource!(TeamMember, TeamMemberId, MemberInput) {
}

interface IManageFunctions : IManageResource!(MemberFunction, MemberFunctionId, FunctionInput) {
}

interface IManageContexts : IManageResource!(ResponsibilityContext, ResponsibilityContextId, ContextInput) {
}

interface IManageRules : IManageResource!(ResponsibilityRule, ResponsibilityRuleId, RuleInput) {
  /// active | inactive | draft (Configure).
  ResponsibilityRule setStatus(TenantId t, ResponsibilityRuleId id, string status, const Caller caller);
}

interface IManageDefinitions : IManageResource!(ResponsibilityDefinition, ResponsibilityDefinitionId, DefinitionInput) {
}

interface IDetermineAgents {
  /// Determine the responsible agents of a business object (Determine) and
  /// log the determination; a simulation (Read) evaluates the same way but
  /// stores nothing. Unknown or inactive contexts throw (and are logged).
  DeterminationLog determine(DetermineRequest r);
}

interface IDeterminationLogs {
  /// Newest first.
  DeterminationLog[] list(TenantId t, const Caller caller);
  DeterminationLog get(TenantId t, DeterminationLogId id, const Caller caller);
  /// Remove one entry (Admin).
  void remove(TenantId t, DeterminationLogId id, const Caller caller);
  /// Remove the entries beyond the retention (Admin).
  PurgeResult purge(TenantId t, const Caller caller);
}

/// Periodic clean-up of a tenant.
interface IHousekeeping {
  /// Purge the audit log and the determination log beyond their retention,
  /// remove memberships expired longer than the member retention and
  /// deactivate expired definitions.
  HousekeepingResult run(TenantId t, UserId actor);
}
