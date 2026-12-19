/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Commands of the file storage.
module uim.platform.integration_suite.application.dtos.files;

import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

struct UploadFileCommand {
  TenantId tenantId;
  Caller caller;
  string fileName;
  string folder;
  string packageId; /// "" = none
  string description;
  immutable(ubyte)[] content;
  string channel = "ui";
}
