/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A file of the file storage: ABAP sources and transports (.abap, .txt,
/// .xml/abapGit), specifications, test data or documentation, optionally
/// assigned to an ABAP program and filed in a virtual folder. The
/// entity holds the metadata; the bytes live in the file storage port.
module uim.platform.abap_compiler.domain.entities.stored_file;

import uim.platform.abap_compiler;

mixin(ShowModule!());

@safe:

/// The largest file of the file storage (the request size limit applies too).
enum size_t maxStoredFileBytes = 16 * 1024 * 1024;

struct StoredFile {
  TenantId tenantId;
  StoredFileId id;

  string name; /// file name as uploaded (no path)
  string folder; /// optional virtual folder ("wsdl/s4")
  string programId; /// optional ABAP program of the repository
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
    if (programId.length)
      requireId(programId, "programId");
    if (name.canFind('/') || name.canFind('\\') || name == "." || name == "..")
      throw AbapException.invalid("error.invalidFileName", name);
    foreach (part; folder.split("/"))
      if (part == "." || part == ".." || part.canFind('\\'))
        throw AbapException.invalid("error.invalidFolder", folder);
  }
}

/// A file name without directories ("C:\\tmp\\a.wsdl" → "a.wsdl").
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

/// The MIME type of a file name (ABAP artifacts first).
string mimeTypeOf(string name) pure {
  import std.uni : toLower;
  import std.path : extension;

  switch (extension(name).toLower) {
  case ".xml", ".xsl", ".xslt", ".xsd", ".wsdl", ".edmx", ".slnk", ".nugg":
    return "application/xml";
  case ".json":
    return "application/json";
  case ".yaml", ".yml":
    return "application/yaml";
  case ".csv":
    return "text/csv";
  case ".txt", ".abap", ".prog", ".clas", ".intf", ".fugr", ".md", ".log", ".js":
    return "text/plain";
  case ".pdf":
    return "application/pdf";
  case ".zip":
    return "application/zip";
  case ".pem", ".crt", ".cer":
    return "application/x-x509-ca-cert";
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
  f.name = "zreport.abap";
  f.validate();
  assert(f.path == "zreport.abap");
  f.folder = "sources/fi";
  assert(f.path == "sources/fi/zreport.abap");
  f.folder = "../etc";
  assert(failsWith(AbapErrorKind.invalid, () { f.validate(); }));
  assert(baseFileName("C:\\tmp\\a.abap") == "a.abap" && baseFileName("/x/y/b.txt") == "b.txt");
  assert(normalizeFolder(" /a//b/ ") == "a/b" && normalizeFolder("") == "");
  assert(mimeTypeOf("ZReport.ABAP") == "text/plain" && mimeTypeOf("Orders.WSDL") == "application/xml" && mimeTypeOf("x.bin") == "application/octet-stream");
}
