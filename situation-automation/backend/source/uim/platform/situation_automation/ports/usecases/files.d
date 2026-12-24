/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the file storage.
///
///   Read     list, read and download files
///   Process  upload files; change and delete the own files
///   Manage   change and delete every file of the tenant
module uim.platform.situation_automation.ports.usecases.files;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

interface IManageFiles {
  /// Store a new file (quota: maxFileBytes per file, maxTenantFileBytes per tenant).
  StoredFile upload(UploadFileRequest r);
  /// Rename, move or describe a file (owner or Manage).
  StoredFile update(UpdateFileRequest r);
  StoredFile get(TenantId t, StoredFileId id, const Caller caller);
  /// The files of the tenant; folder "" = all, else the folder and its subfolders.
  StoredFile[] list(TenantId t, const Caller caller, string folder = "");
  /// Metadata and content (Read).
  FileDownload download(TenantId t, StoredFileId id, const Caller caller);
  /// Remove metadata and content (owner or Manage).
  void remove(TenantId t, StoredFileId id, const Caller caller);
  /// Used bytes, file count and the limits.
  FileUsage usage(TenantId t, const Caller caller);
}
