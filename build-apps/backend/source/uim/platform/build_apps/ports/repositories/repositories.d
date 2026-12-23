/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.build_apps.ports.repositories.repositories;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

/// The content of an application references it ("applicationId").
interface IApplicationRepository : IBuildAppsRepository!(Application, ApplicationId) {
}

interface IPageRepository : IBuildAppsRepository!(Page, PageId) {
}

interface IUIComponentRepository : IBuildAppsRepository!(UIComponent, UIComponentId) {
}

interface IDataEntityRepository : IBuildAppsRepository!(DataEntity, DataEntityId) {
}

interface IDataConnectionRepository : IBuildAppsRepository!(DataConnection, DataConnectionId) {
}

interface ILogicFlowRepository : IBuildAppsRepository!(LogicFlow, LogicFlowId) {
}

interface IProjectMemberRepository : IBuildAppsRepository!(ProjectMember, ProjectMemberId) {
}

interface IAppBuildRepository : IBuildAppsRepository!(AppBuild, AppBuildId) {
  /// Number of builds started at or after since (std time).
  size_t countSince(TenantId t, long since);
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IBuildAppsRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IBuildAppsRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IBuildAppsRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IBuildAppsRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct BuildAppsRepositories {
  IApplicationRepository applications;
  IPageRepository pages;
  IUIComponentRepository components;
  IDataEntityRepository entities;
  IDataConnectionRepository connections;
  ILogicFlowRepository flows;
  IAppBuildRepository builds;
  IProjectMemberRepository members;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
