/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A document of a tenant: manifests, runbooks, certificates, logs. The entity
/// holds the metadata, IFileStorage the bytes. The content never changes.
module uim.platform.kyma.domain.entities.stored_file;

import uim.platform.kyma;

mixin(ShowModule!());

@safe:

struct StoredFile {
  mixin TenantEntity!StoredFileId;

  string name; /// file name without path
  string folder; /// "runbooks/2026", "" = top level
  string description;

  // set by the service
  string mimeType;
  long sizeBytes;
  string sha256;

  /// "runbooks/2026/restore.md"
  string path() const {
    return folder.length > 0 ? folder ~ "/" ~ name : name;
  }
}
