/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A static file of an application version: the metadata lives in the
/// document store, the bytes in the file content store (port
/// IFileContentStore) under the id of the file. The path is relative to the
/// root of the version ("i18n/i18n_de.properties").
module uim.platform.html_repository.domain.entities.app_file;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

struct AppFile {
  mixin TenantEntity!AppFileId;

  HtmlAppId appId;
  AppVersionId versionId;
  AppHostId appHostId; /// the host of the application (quota)
  string path;
  string contentType = "application/octet-stream";
  long size; /// bytes
  string sha256; /// hex checksum of the content (also the ETag)

  /// The strong ETag of the content.
  string etag() const {
    return "\"" ~ (sha256.length > 32 ? sha256[0 .. 32] : sha256) ~ "\"";
  }

  /// The file name (last segment of the path).
  string name() const {
    auto slash = path.lastIndexOf('/');
    return slash >= 0 ? path[slash + 1 .. $] : path;
  }

  void validate() const {
    requireId(id.value, "id");
    requireId(versionId.value, "versionId");
    requireFilePath(path);
    requireMaxLength(contentType, 255, "contentType");
    if (!isValidContentType(contentType))
      throw HtmlRepositoryException.invalid("error.contentType", contentType);
    if (size < 0)
      throw HtmlRepositoryException.invalid("error.range", "@field.size", "0", long.max.to!string);
  }
}

///
unittest {
  AppFile f;
  f.id = AppFileId("f1");
  f.versionId = AppVersionId("v1");
  f.path = "i18n/i18n.properties";
  f.contentType = "text/plain";
  f.sha256 = "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad";
  f.validate();
  assert(f.name == "i18n.properties" && f.etag == "\"ba7816bf8f01cfea414140de5dae2223\"");
  f.path = "../etc/passwd";
  assert(failsWith(HtmlRepositoryErrorKind.invalid, () { f.validate(); }));
}
