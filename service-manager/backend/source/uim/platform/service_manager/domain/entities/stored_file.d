/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A document of a tenant: broker certificates, manuals, configuration
/// files, logs. The entity holds the metadata, IFileStorage the bytes. The
/// content of a file never changes; a new version is a new file.
module uim.platform.service_manager.domain.entities.stored_file;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

struct StoredFile {
  mixin TenantEntity!StoredFileId;

  string name; /// file name without path
  string folder; /// "certificates/2026", "" = top level
  string description;
  ServiceInstanceId instanceId; /// optional: the service instance it belongs to
  string mimeType; /// derived from the name
  long sizeBytes;
  string sha256; /// lower case hex

  /// "certificates/2026/broker.pem"
  string path() const {
    return folder.length ? folder ~ "/" ~ name : name;
  }

  void validate() const {
    requireText(name, "fileName");
    requireFilePath(name, folder);
    requireMaxLength(description, 1000, "description");
  }
}

///
unittest {
  StoredFile f;
  assert(failsWith(ServiceManagerErrorKind.invalid, () { f.validate(); }));
  f.name = "a.pem";
  f.validate();
  assert(f.path == "a.pem");
  f.folder = "x/y";
  assert(f.path == "x/y/a.pem");
  f.folder = "x/../y";
  assert(failsWith(ServiceManagerErrorKind.invalid, () { f.validate(); }));
}
