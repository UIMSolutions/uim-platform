/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Requests and results of the static files of application versions.
module uim.platform.html_repository.application.dtos.files;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

struct UploadFileRequest {
  TenantId tenantId;
  Caller caller;
  string versionId;
  string path; /// relative to the root of the version
  string contentType; /// "" = derived from the path
  const(ubyte)[] content;
}

struct UploadArchiveRequest {
  TenantId tenantId;
  Caller caller;
  string versionId;
  const(ubyte)[] content; /// a ZIP archive
  string root; /// folder of the archive to extract ("" = the common top folder, if any)
}

struct UpdateFileRequest {
  TenantId tenantId;
  Caller caller;
  string id;
  Patch!string path;
  Patch!string contentType;
  Patch!(const(ubyte)[]) content;
}

struct FileDownload {
  AppFile file;
  ubyte[] content;
}

struct FileUsage {
  long files;
  long bytes;
  long maxFileBytes; /// 0 = unlimited
  long maxTenantBytes; /// 0 = unlimited

  /// Percent of the tenant quota in use (0 if unlimited).
  long percent() const {
    return maxTenantBytes > 0 ? min(100, bytes * 100 / maxTenantBytes) : 0;
  }
}
