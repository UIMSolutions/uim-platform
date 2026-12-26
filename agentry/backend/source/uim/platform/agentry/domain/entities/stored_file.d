/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.domain.entities.stored_file;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// A document of a tenant: release artifacts, manuals, logs. The entity holds
/// the metadata, IFileStorage the bytes. The content of a file never changes.
struct StoredFile {
  mixin TenantEntity!(StoredFileId);

  string name; /// file name without path
  string folder; /// "releases/2026", "" = top level
  string description;
  MobileApplicationId applicationId; /// optional
  @readOnly string mimeType;
  @readOnly long sizeBytes;
  @readOnly string sha256;

  /// "releases/2026/app.apk"
  string path() const {
    return folder.length ? folder ~ "/" ~ name : name;
  }
}
