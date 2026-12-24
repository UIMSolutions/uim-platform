/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the static files of application versions.
///
///   Read     list files, read their metadata and download them
///   Deploy   upload (create or replace by path), change and delete the files
///            of draft versions; upload ZIP archives
module uim.platform.html_repository.ports.usecases.files;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

interface IManageAppFiles {
  /// Store a file in a draft version; a file at the same path is replaced
  /// (limits: maxFileBytes per file, maxTenantFileBytes per tenant).
  AppFile upload(UploadFileRequest r);
  /// Extract a ZIP archive into a draft version (replacing files of the same paths).
  ArchiveResult uploadArchive(UploadArchiveRequest r);
  /// Move a file or replace its content (draft versions only).
  AppFile update(UpdateFileRequest r);
  AppFile get(TenantId t, AppFileId id, const Caller caller);
  /// The files of a version ("" = all files of the tenant), ordered by path.
  AppFile[] list(TenantId t, const Caller caller, string versionId = "");
  /// Metadata and content (Read).
  FileDownload download(TenantId t, AppFileId id, const Caller caller);
  /// Remove metadata and content (draft versions only).
  void remove(TenantId t, AppFileId id, const Caller caller);
  /// Used bytes, file count and the limits of the tenant.
  FileUsage usage(TenantId t, const Caller caller);
}
