/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Requests and results of the file storage.
module uim.platform.datasphere_composer.application.dtos.files;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

struct UploadFileRequest {
  TenantId tenantId;
  Caller caller;
  string id; /// "" = generated
  string name; /// file name (directories a browser sends are dropped)
  string folder;
  string description;
  string contentType; /// "" = derived from the file name
  const(ubyte)[] content;
}

struct UpdateFileRequest {
  TenantId tenantId;
  Caller caller;
  string id;
  Patch!string name;
  Patch!string folder;
  Patch!string description;
}

struct FileDownload {
  StoredFile file;
  immutable(ubyte)[] content;
}

struct FileUsage {
  long files;
  long bytes;
  long maxFileBytes; /// largest single file
  long quotaBytes; /// all files of the tenant (0 = unlimited)
}
