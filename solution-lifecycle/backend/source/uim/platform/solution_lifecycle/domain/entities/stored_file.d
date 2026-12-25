/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A file of the file storage: MTA archives (.mtar), deployment and
/// extension descriptors, release notes or documentation, optionally
/// assigned to a registered archive and filed in a virtual folder. The
/// entity holds the metadata; the bytes live in the file storage port.
module uim.platform.solution_lifecycle.domain.entities.stored_file;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

/// Upper limit of the setting maxFileBytes (a file is held in memory while it is stored or sent).
enum size_t maxStoredFileBytes = 256 * 1024 * 1024;

struct StoredFile {
  TenantId tenantId;
  StoredFileId id;

  string name; /// file name as uploaded (no path)
  string folder; /// optional virtual folder ("releases/shop")
  string archiveId; /// optional registered archive
  string description;
  string mimeType; /// from the file extension
  long sizeBytes;
  string sha256;
  string uploadedBy;
  long uploadedAt; /// std time

  bool isNull() const {
    return id.value.length == 0;
  }

  /// "folder/name" (or the name only).
  string path() const {
    return folder.length ? folder ~ "/" ~ name : name;
  }

  void validate() const {
    requireId(id.value, "fileId");
    requireText(name, "fileName");
    requireMaxLength(name, 255, "fileName");
    requireMaxLength(folder, 255, "folder");
    requireMaxLength(description, 1000, "description");
    if (archiveId.length)
      requireId(archiveId, "archiveId");
    if (name.canFind('/') || name.canFind('\\') || name == "." || name == "..")
      throw SolutionLifecycleException.invalid("error.fileName", name);
    foreach (part; folder.split("/"))
      if (part == "." || part == ".." || part.canFind('\\'))
        throw SolutionLifecycleException.invalid("error.invalidFolder", folder);
  }
}

/// A file name without directories ("C:\\tmp\\a.mtar" → "a.mtar").
string baseFileName(string name) pure {
  auto n = name.strip;
  auto slash = n.lastIndexOf('/');
  auto back = n.lastIndexOf('\\');
  auto cut = slash > back ? slash : back;
  return cut >= 0 ? n[cut + 1 .. $] : n;
}

/// A folder without leading / trailing / doubled slashes.
string normalizeFolder(string folder) pure {
  return folder.strip.split("/").map!(p => p.strip).filter!(p => p.length > 0).join("/");
}

/// The MIME type of a file name (by its extension).
string mimeTypeOf(string name) pure {
  import std.uni : toLower;
  import std.path : extension;

  switch (extension(name).toLower) {
  case ".xml", ".xsd", ".edmx":
    return "application/xml";
  case ".json":
    return "application/json";
  case ".yaml", ".yml", ".mtaext":
    return "application/yaml";
  case ".csv":
    return "text/csv";
  case ".txt", ".properties", ".md", ".log", ".js":
    return "text/plain";
  case ".pdf":
    return "application/pdf";
  case ".zip", ".mtar", ".jar", ".war":
    return "application/zip";
  case ".png":
    return "image/png";
  case ".jpg", ".jpeg":
    return "image/jpeg";
  default:
    return "application/octet-stream";
  }
}

///
unittest {
  StoredFile f;
  f.id = StoredFileId("f1");
  f.name = "shop.mtar";
  f.validate();
  assert(f.path == "shop.mtar");
  f.folder = "releases/shop";
  assert(f.path == "releases/shop/shop.mtar");
  f.folder = "../etc";
  assert(failsWith(SolutionLifecycleErrorKind.invalid, () { f.validate(); }));
  assert(baseFileName("C:\\tmp\\a.json") == "a.json" && baseFileName("/x/y/b.txt") == "b.txt");
  assert(normalizeFolder(" /a//b/ ") == "a/b" && normalizeFolder("") == "");
  assert(mimeTypeOf("Shop.MTAR") == "application/zip" && mimeTypeOf("dev.mtaext") == "application/yaml");
  assert(mimeTypeOf("mtad.json") == "application/json" && mimeTypeOf("x.bin") == "application/octet-stream");
}
