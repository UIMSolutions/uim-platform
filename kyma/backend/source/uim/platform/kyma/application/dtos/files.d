/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Requests and results of the file storage.
module uim.platform.kyma.application.dtos.files;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// The fields of a file its users maintain.
struct FileSpec {
  string name;
  string folder;
  string description;
}

/// Limits of the file storage; quotaBytes 0 = unlimited.
struct FileLimits {
  long maxFileBytes = 32L * 1024 * 1024;
  long quotaBytes = 1024L * 1024 * 1024;
}

/// Space used by a tenant.
struct FileUsage {
  size_t files;
  long bytes;
  long limitBytes; /// 0 = unlimited
}
