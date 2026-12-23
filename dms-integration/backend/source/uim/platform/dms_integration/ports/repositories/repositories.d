/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driven ports of the aggregates.
module uim.platform.dms_integration.ports.repositories.repositories;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

interface IContentRepositoryRepository : IDmsRepository!(ContentRepository, RepositoryId) {
}

/// Folders reference their repository and parent ("repositoryId", "parentFolderId").
interface IFolderRepository : IDmsRepository!(Folder, FolderId) {
}

/// Documents reference their repository and folder ("repositoryId", "folderId").
interface IDocumentRepository : IDmsRepository!(Document, DocumentId) {
}

/// Versions reference their document ("documentId").
interface IDocumentVersionRepository : IDmsRepository!(DocumentVersion, DocumentVersionId) {
}

/// Permissions reference their target ("repositoryId", "folderId", "documentId").
interface IPermissionRepository : IDmsRepository!(Permission, PermissionId) {
}

/// The tenant registry (stored in the provider tenant).
interface ITenantEntryRepository : IDmsRepository!(TenantEntry, TenantEntryId) {
  /// Remove every record of the tenant in every collection; returns the count.
  size_t purgeTenant(TenantId t);
}

interface IRoleRepository : IDmsRepository!(Role, RoleId) {
}

interface IUserAccountRepository : IDmsRepository!(UserAccount, UserAccountId) {
}

interface ILogEntryRepository : IDmsRepository!(LogEntry, LogEntryId) {
  /// Entries created before the cut-off (std time) are removed; returns the count.
  size_t removeBefore(TenantId t, long cutoff);
  /// Number of entries created at or after since (optionally warnings and errors only).
  size_t countSince(TenantId t, long since, bool warningsOnly = false);
  /// Entries created at or after since, newest first.
  LogEntry[] findSince(TenantId t, long since);
}

/// All repositories (passed to the interactors as one bundle).
struct DmsRepositories {
  IContentRepositoryRepository repositories;
  IFolderRepository folders;
  IDocumentRepository documents;
  IDocumentVersionRepository versions;
  IPermissionRepository permissions;
  ITenantEntryRepository tenants;
  IRoleRepository roles;
  IUserAccountRepository users;
  ILogEntryRepository logs;
}
