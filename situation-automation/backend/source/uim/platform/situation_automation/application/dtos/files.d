/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Requests and results of the file storage.
module uim.platform.situation_automation.application.dtos.files;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

struct UploadFileRequest {
  TenantId tenantId;
  Caller caller;
  string name; /// a client path is reduced to its file name
  string folder;
  string description;
  string contentType; /// "" = derived from the file name
  string[] labels;
  const(ubyte)[] content;
}

struct UpdateFileRequest {
  TenantId tenantId;
  Caller caller;
  string id;
  Patch!string name;
  Patch!string folder;
  Patch!string description;
  Patch!(string[]) labels;
}

struct FileDownload {
  StoredFile file;
  ubyte[] content;
}

struct FileUsage {
  long files;
  long bytes;
  long maxFileBytes; /// 0 = unlimited
  long maxTenantBytes; /// 0 = unlimited
  string[] folders; /// the folders in use, sorted

  /// Percent of the tenant quota in use (0 if unlimited).
  long percent() const {
    return maxTenantBytes > 0 ? min(100, bytes * 100 / maxTenantBytes) : 0;
  }
}
