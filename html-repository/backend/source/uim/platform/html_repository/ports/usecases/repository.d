/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Use cases of the repository model and of the platform around it.
///
/// Reading needs Read; applications, versions, files and deployments need
/// Deploy; app hosts, routes, suspending hosts and the content cache Manage.
/// Admin may do everything.
module uim.platform.html_repository.ports.usecases.repository;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

/// App hosts: names are unique per tenant; quota of the plan. Deleting one is
/// refused while it owns applications.
interface IManageAppHosts : IManageResource!(AppHost, AppHostId, AppHostInput) {
  /// Content of the host is not served, nothing can be deployed (Manage).
  AppHost suspend(TenantId t, AppHostId id, string reason, const Caller caller);
  AppHost resume(TenantId t, AppHostId id, const Caller caller);
  /// Bytes stored by the applications of the host (Read).
  long usedBytes(TenantId t, AppHostId id, const Caller caller);
}

/// Applications: names are unique per tenant and part of the content URL;
/// they belong to a host of plan app-host. Deploying activates a version
/// atomically (zero downtime): the previous active version becomes deprecated.
interface IManageApps : IManageResource!(HtmlApp, HtmlAppId, AppInput) {
  /// Activate a version (draft: deploy; deprecated: rollback). A version that
  /// cannot go live is recorded as a failed deployment and refused.
  Deployment deploy(DeployRequest r);
  /// Take the active version down (it becomes deprecated).
  Deployment undeploy(TenantId t, HtmlAppId id, string message, const Caller caller);
}

/// Versions of an application: unique version codes per application;
/// only drafts change; the active version cannot be deleted.
interface IManageVersions : IManageResource!(AppVersion, AppVersionId, VersionInput) {
  /// draft | deprecated → archived (housekeeping removes it after the retention).
  AppVersion archive(TenantId t, AppVersionId id, const Caller caller);
  /// A new draft with the files of a version (the start of the next release).
  AppVersion copy(TenantId t, AppVersionId id, string versionCode, const Caller caller);
}

/// Routes of the application router: unique sources per tenant (Manage).
interface IManageRoutes : IManageResource!(AppRoute, AppRouteId, RouteInput) {
  /// Which route, application, version and file answer a path (Read).
  RouteResolution resolve(TenantId t, string path, const Caller caller);
}

/// The deployment history (Read).
interface IDeploymentHistory {
  /// Newest first; appId "" = all applications.
  Deployment[] list(TenantId t, const Caller caller, string appId = "");
  Deployment get(TenantId t, DeploymentId id, const Caller caller);
}

/// Delivery of static content (the app-runtime of the repository).
interface IDeliverContent {
  /// The file of an application's active version ("" = the entry point).
  /// Private applications need Read; public ones are anonymous.
  ContentResponse byApp(ContentRequest r, string appName);
  /// The content a route answers for a request path.
  ContentResponse byRoute(ContentRequest r);
  /// Usage of the content cache of the tenant (Read).
  ContentCacheStats cacheStats(TenantId t, const Caller caller);
  /// Empty the content cache of the tenant (Manage); returns the entries.
  PurgeResult purgeCache(TenantId t, const Caller caller);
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
  /// Purge archived versions, deployment records and the audit log beyond their retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
