/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Use cases of the solution lifecycle and of the platform around it.
///
/// Reading needs Read; registering archives, deploying, updating,
/// subscribing and following or aborting operations Deploy; undeploying,
/// unsubscribing and deleting archives Manage. Admin administers tenants,
/// users and roles.
module uim.platform.solution_lifecycle.ports.usecases.solutions;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// MTA archives: one per MTA, version and namespace. Deleting one needs
/// Manage and is refused while a solution or a running operation uses it.
interface IManageArchives : IManageResource!(MtaArchive, MtaArchiveId, ArchiveInput) {
}

/// Solutions and subscriptions change by asynchronous operations: every
/// start answers with the operation to follow. Only one operation runs per
/// solution or subscription at a time.
interface IManageSolutions {
  Mta getSolution(TenantId t, MtaId id, const Caller caller);
  Mta[] listSolutions(TenantId t, const Caller caller);
  MtaSubscription getSubscription(TenantId t, MtaSubscriptionId id, const Caller caller);
  MtaSubscription[] listSubscriptions(TenantId t, const Caller caller);
  /// Deployed solutions of other tenants the tenant can subscribe to.
  Mta[] listProvided(TenantId t, const Caller caller);

  /// Subscriptions of other tenants to a solution.
  size_t countSubscribers(TenantId t, MtaId id);

  /// First deployment from an archive (Deploy; quota of the plan). A failed
  /// first deployment may be repeated.
  MtaOperation deploy(DeployRequest r);
  /// Deploy another archive of the same MTA over a solution (Deploy).
  MtaOperation update(UpdateMtaRequest r);
  /// Remove a solution (Manage); refused while other tenants are subscribed.
  MtaOperation undeploy(TenantId t, MtaId id, const Caller caller);
  /// Subscribe to a provided solution of another tenant (Deploy; quota of the plan).
  MtaOperation subscribe(SubscribeRequest r);
  MtaOperation unsubscribe(TenantId t, MtaSubscriptionId id, const Caller caller);
}

/// The operations of a tenant.
interface IFollowOperations {
  MtaOperation get(TenantId t, MtaOperationId id, const Caller caller);
  MtaOperation[] list(TenantId t, const Caller caller);
  /// Advance the operation by one step and return its state (Deploy; ended
  /// operations are returned as they are).
  MtaOperation poll(TenantId t, MtaOperationId id, const Caller caller);
  /// Stop an active operation; the solution or subscription gets its previous state back (Deploy).
  MtaOperation abort(TenantId t, MtaOperationId id, const Caller caller);
  /// Advance every active operation of the tenant by one step (worker); returns their number.
  size_t advanceAll(TenantId t);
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
  /// Purge ended operations and the audit log beyond their retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
