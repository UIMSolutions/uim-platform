/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.html_repository.ports.repositories.repositories;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// Applications reference their host ("appHostId").
interface IAppHostRepository : IHtmlRepositoryRepository!(AppHost, AppHostId) {
}

interface IHtmlAppRepository : IHtmlRepositoryRepository!(HtmlApp, HtmlAppId) {
  /// The application of a name (HtmlApp.init if there is none; names are unique per tenant).
  HtmlApp findByName(TenantId t, string name);
}

/// Versions reference their application ("appId") and its host ("appHostId").
interface IAppVersionRepository : IHtmlRepositoryRepository!(AppVersion, AppVersionId) {
}

/// Files reference their version ("versionId"), application ("appId") and host ("appHostId").
interface IAppFileRepository : IHtmlRepositoryRepository!(AppFile, AppFileId) {
  /// Sum of the sizes of the tenant's files (quota).
  long totalBytes(TenantId t);
  /// Sum of the sizes of the files whose reference attribute has the value.
  long bytesByReference(TenantId t, string attribute, string value);
  /// The file of a version at a path (AppFile.init if there is none).
  AppFile findByPath(TenantId t, AppVersionId versionId, string path);
}

interface IAppRouteRepository : IHtmlRepositoryRepository!(AppRoute, AppRouteId) {
}

interface IDeploymentRepository : IHtmlRepositoryRepository!(Deployment, DeploymentId) {
  /// Records created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IHtmlRepositoryRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IHtmlRepositoryRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IHtmlRepositoryRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IHtmlRepositoryRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct HtmlRepositoryRepositories {
  IAppHostRepository hosts;
  IHtmlAppRepository apps;
  IAppVersionRepository versions;
  IAppFileRepository files;
  IAppRouteRepository routes;
  IDeploymentRepository deployments;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
