/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the file storage: upload, download, list, change the
/// metadata and delete files. Reading needs Read, writing Configure.
module uim.platform.datasphere_composer.ports.usecases.files;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

interface IManageFiles {
  StoredFile upload(UploadFileRequest r);
  /// Metadata and content; the checksum is verified (error.fileDamaged).
  FileDownload download(TenantId t, StoredFileId id, const Caller caller);
  StoredFile get(TenantId t, StoredFileId id, const Caller caller);
  /// The files of the tenant, optionally of one folder (and its subfolders), newest first.
  StoredFile[] list(TenantId t, const Caller caller, string folder = "", string query = "");
  /// The folders in use, sorted.
  string[] folders(TenantId t, const Caller caller);
  /// Rename, move (folder) or describe a file.
  StoredFile update(UpdateFileRequest r);
  void remove(TenantId t, StoredFileId id, const Caller caller);
  FileUsage usage(TenantId t, const Caller caller);
}
