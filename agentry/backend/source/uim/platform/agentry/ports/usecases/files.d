/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Driving port of the file storage.
module uim.platform.agentry.ports.usecases.files;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

struct FileUpload {
  TenantId tenantId;
  string name;
  string folder;
  string description;
  MobileApplicationId applicationId;
  const(ubyte)[] content;
}

/// Space used by a tenant; limitBytes 0 = unlimited.
struct FileUsage {
  size_t files;
  long bytes;
  long limitBytes;
}

/// create() is refused: files only come from an upload. update() changes name,
/// folder, description and application, never the content.
interface IManageFiles : IManageResource!StoredFile {
  UsecaseResult upload(FileUpload upload, UserId by);
  /// null if the file does not exist.
  immutable(ubyte)[] content(TenantId tenantId, string id);
  FileUsage usage(TenantId tenantId);
  /// Largest accepted file in bytes.
  long maxFileBytes();
}
