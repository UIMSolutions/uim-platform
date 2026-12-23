/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Use cases of the design model, of builds and of the platform around them.
///
/// Reading needs Read. Changing the content of an application needs Design and
/// the project role owner or editor; its members and its deletion the role
/// owner; building Build and at least the role tester. Admin may do everything.
module uim.platform.build_apps.ports.usecases.design;

import uim.platform.build_apps;

mixin(ShowModule!());

@safe:

/// Applications: names are unique per tenant; quota of the plan. The creator
/// becomes the first owner. Deleting one deletes its content.
interface IManageApplications : IManageResource!(Application, ApplicationId, ApplicationInput) {
}

/// Pages: routes are unique per application, at most one start page.
interface IManagePages : IManageResource!(Page, PageId, PageInput) {
}

/// The palette of the tenant. Components used by a page cannot be deleted.
interface IManageComponents : IManageResource!(UIComponent, UIComponentId, ComponentInput) {
}

interface IManageEntities : IManageResource!(DataEntity, DataEntityId, EntityInput) {
}

interface IManageConnections : IManageResource!(DataConnection, DataConnectionId, ConnectionInput) {
}

interface IManageFlows : IManageResource!(LogicFlow, LogicFlowId, FlowInput) {
}

/// Members of a project: one entry per user, always at least one active owner.
interface IManageMembers : IManageResource!(ProjectMember, ProjectMemberId, MemberInput) {
}

/// The check and the builds of applications.
interface IBuild {
  /// The findings of an application, errors first (Read).
  Finding[] check(TenantId t, ApplicationId id, const Caller caller);
  /// Check the application and bundle its definition (Build); a failed build
  /// is an answer, not an exception.
  AppBuild start(StartBuildRequest r);
  AppBuild get(TenantId t, AppBuildId id, const Caller caller);
  /// Newest first.
  AppBuild[] list(TenantId t, const Caller caller);
  /// Release a successful build (Design): it replaces the released build of
  /// its target, the application is published.
  AppBuild deploy(TenantId t, AppBuildId id, string deployUrl, const Caller caller);
  /// Withdraw a released build; without another one the application is active again.
  AppBuild withdraw(TenantId t, AppBuildId id, const Caller caller);
  /// Refused for released builds (Design).
  void remove(TenantId t, AppBuildId id, const Caller caller);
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
  /// Purge old builds (not the deployed or the last one of an application)
  /// and the audit log beyond their retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
