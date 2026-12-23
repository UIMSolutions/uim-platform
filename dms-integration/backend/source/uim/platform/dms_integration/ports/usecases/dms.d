/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving ports of the document management: repositories, folders,
/// documents with versions, permissions, the tenant registry and the
/// housekeeping.
module uim.platform.dms_integration.ports.usecases.dms;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// Repositories (read: Read; write and check: Manage). Names are unique per
/// tenant; at most one is the default; repositories with content cannot be
/// deleted.
interface IManageRepositories : IManageResource!(ContentRepository, RepositoryId, RepositoryInput) {
  /// Check the configuration and store the outcome.
  RepositoryCheckResult check(TenantId t, RepositoryId id, const Caller caller, string language = "en");
  /// The default repository ("" if there is none).
  RepositoryId defaultRepository(TenantId t);
  /// Bytes used by the current content of the documents.
  long usedBytes(TenantId t, RepositoryId id);
}

/// Folders (read: Read; write: Write; delete: Manage). Names are unique per
/// parent; only empty folders can be deleted.
interface IManageFolders : IManageResource!(Folder, FolderId, FolderInput) {
  /// The folders directly below a parent ("" = the root) of a repository.
  Folder[] children(TenantId t, RepositoryId repository, FolderId parent, const Caller caller);
}

/// Documents (read: Read and the permissions of restricted documents;
/// write: Write; delete, archive and restore: Manage).
interface IManageDocuments : IManageResource!(Document, DocumentId, DocumentInput) {
  /// Reserve the document for the caller.
  Document checkOut(TenantId t, DocumentId id, const Caller caller);
  /// Release the reservation without a new version (the user or Manage).
  Document cancelCheckOut(TenantId t, DocumentId id, const Caller caller);
  /// Freeze the current state as a new version and release the reservation.
  Document checkIn(TenantId t, DocumentId id, CheckInInput input, const Caller caller);
  /// New content. Checked out: the working copy; otherwise (versioned
  /// repository) a minor version right away.
  Document setContent(TenantId t, DocumentId id, ContentInput input, const Caller caller);
  /// The current content (audited).
  ContentResult content(TenantId t, DocumentId id, const Caller caller);
  /// activate / obsolete (Write), archive / restore (Manage).
  Document transition(TenantId t, DocumentId id, DocumentAction action, const Caller caller);
  /// The versions of a document, newest first.
  DocumentVersion[] versions(TenantId t, DocumentId id, const Caller caller);
  /// One version (notFound also if its document is not visible).
  DocumentVersion version_(TenantId t, DocumentVersionId id, const Caller caller);
  /// Every version visible to the caller (OData DocumentVersions).
  DocumentVersion[] allVersions(TenantId t, const Caller caller);
  /// The content of a version (audited).
  ContentResult versionContent(TenantId t, DocumentVersionId id, const Caller caller);
  /// The documents of a folder ("" = the root) of a repository.
  Document[] inFolder(TenantId t, RepositoryId repository, FolderId folder, const Caller caller);
  /// The visible documents by status.
  long[DocumentStatus] countByStatus(TenantId t, const Caller caller);
}

/// Access control entries (read: Read; write: Manage).
interface IManagePermissions : IManageResource!(Permission, PermissionId, PermissionInput) {
  /// The entries of a target ("repository", "folder" or "document").
  Permission[] ofTarget(TenantId t, string kind, string id, const Caller caller);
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
  /// Check the connected repositories that are due, mark expired documents
  /// obsolete, remove expired permissions and purge the audit log beyond
  /// its retention.
  HousekeepingResult run(TenantId t, UserId actor);
}
