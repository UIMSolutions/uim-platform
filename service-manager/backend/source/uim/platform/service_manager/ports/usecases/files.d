/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the file storage.
module uim.platform.service_manager.ports.usecases.files;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

/// Space used by a tenant; limitBytes 0 = unlimited.
struct FileUsage {
  size_t files;
  long bytes;
  long limitBytes;
}

/// create() is refused: files only come from an upload. update() changes name,
/// folder, description and service instance, never the content.
interface IManageFiles : IManageResource!(StoredFile, StoredFileId, FileInput) {
  /// Store a new file (Write).
  StoredFile upload(FileUpload u);
  /// The bytes (Read); throws notFound.
  immutable(ubyte)[] content(TenantId t, StoredFileId id, const Caller caller);
  FileUsage usage(TenantId t, const Caller caller);
  /// Largest accepted file in bytes.
  long maxFileBytes();
}
