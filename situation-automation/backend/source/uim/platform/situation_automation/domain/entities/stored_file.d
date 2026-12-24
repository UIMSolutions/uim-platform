/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A file of the tenant's file storage: the metadata lives in the document
/// store, the bytes in the file content store (port IFileContentStore) under
/// the id of the file. Files are grouped in folders (a flat, "/" separated
/// path); the uploader (createdBy) owns the file.
module uim.platform.situation_automation.domain.entities.stored_file;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

struct StoredFile {
  mixin TenantEntity!StoredFileId;

  string name; /// file name shown and used for downloads (no path)
  string folder; /// "" = root; "reports/2026"
  string description;
  string contentType = "application/octet-stream";
  long size; /// bytes
  string sha256; /// hex checksum of the content
  string[] labels;

  /// The owner (uploader) of the file.
  bool isOwnedBy(UserId user) const {
    return createdBy == user;
  }

  /// "folder/name" (or the name in the root).
  string path() const {
    return folder.length ? folder ~ "/" ~ name : name;
  }

  void validate() const {
    requireId(id.value, "id");
    requireFileName(name);
    requireFolder(folder);
    requireMaxLength(description, 1000, "description");
    requireMaxLength(contentType, 255, "contentType");
    if (!isValidContentType(contentType))
      throw SituationAutomationException.invalid("error.contentType", contentType);
    if (size < 0)
      throw SituationAutomationException.invalid("error.range", "@field.size", "0", long.max.to!string);
    foreach (l; labels)
      requireMaxLength(l, 64, "labels");
  }
}

///
unittest {
  StoredFile f;
  f.id = StoredFileId("f1");
  f.name = "report.pdf";
  f.folder = "reports/2026";
  f.contentType = "application/pdf";
  f.size = 3;
  f.createdBy = UserId("ada");
  f.validate();
  assert(f.path == "reports/2026/report.pdf" && f.isOwnedBy(UserId("ada")) && !f.isOwnedBy(UserId("bob")));
  f.name = "../etc/passwd";
  assert(failsWith(SituationAutomationErrorKind.invalid, () { f.validate(); }));
  f.name = "ok.txt";
  f.folder = "a/../b";
  assert(failsWith(SituationAutomationErrorKind.invalid, () { f.validate(); }));
}
