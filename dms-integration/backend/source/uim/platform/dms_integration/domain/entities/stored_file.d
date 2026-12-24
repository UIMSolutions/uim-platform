/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A file of the file storage: the content of a document version (then
/// documentId is set) or an attachment of the tenant, filed in a virtual
/// folder. The entity holds the metadata; the bytes live in the file
/// storage port.
module uim.platform.dms_integration.domain.entities.stored_file;

import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// The largest file of the file storage (the request size limit applies too).
enum size_t maxStoredFileBytes = 16 * 1024 * 1024;

struct StoredFile {
  TenantId tenantId;
  StoredFileId id;

  string name; /// file name as uploaded (no path)
  string folder; /// optional virtual folder ("schemas/orders")
  string documentId; /// optional document the file is the content of
  string description;
  string mimeType; /// from the file extension
  long sizeBytes;
  string sha256;
  string uploadedBy;
  long uploadedAt; /// std time

  bool isNull() const {
    return id.value.length == 0;
  }

  /// Does the file match a search term (case-insensitive part of the name,
  /// folder, description or MIME type)? An empty term matches every file.
  bool matches(string term) const @trusted {
    import std.uni : toLower;
    import std.algorithm.searching : canFind;

    auto t = term.strip.toLower;
    if (t.length == 0)
      return true;
    foreach (text; [name, folder, description, mimeType])
      if (text.toLower.canFind(t))
        return true;
    return false;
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
    if (documentId.length)
      requireId(documentId, "documentId");
    if (name.canFind('/') || name.canFind('\\') || name == "." || name == "..")
      throw DmsException.invalid("error.invalidFileName", name);
    foreach (part; folder.split("/"))
      if (part == "." || part == ".." || part.canFind('\\'))
        throw DmsException.invalid("error.invalidFolder", folder);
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

/// The MIME type of a file name (office documents first).
string mimeTypeOf(string name) pure {
  import std.uni : toLower;
  import std.path : extension;

  switch (extension(name).toLower) {
  case ".xml", ".xsl", ".xslt", ".xsd", ".wsdl", ".edmx":
    return "application/xml";
  case ".json", ".avsc", ".jsonl":
    return "application/json";
  case ".yaml", ".yml":
    return "application/yaml";
  case ".csv":
    return "text/csv";
  case ".txt", ".proto", ".md", ".log", ".js":
    return "text/plain";
  case ".pdf":
    return "application/pdf";
  case ".doc":
    return "application/msword";
  case ".docx":
    return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
  case ".xls":
    return "application/vnd.ms-excel";
  case ".xlsx":
    return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
  case ".ppt":
    return "application/vnd.ms-powerpoint";
  case ".pptx":
    return "application/vnd.openxmlformats-officedocument.presentationml.presentation";
  case ".odt":
    return "application/vnd.oasis.opendocument.text";
  case ".rtf":
    return "application/rtf";
  case ".html", ".htm":
    return "text/html";
  case ".gif":
    return "image/gif";
  case ".svg":
    return "image/svg+xml";
  case ".tif", ".tiff":
    return "image/tiff";
  case ".eml":
    return "message/rfc822";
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
  f.name = "orders.avsc";
  f.validate();
  assert(f.path == "orders.avsc");
  f.folder = "schemas/orders";
  assert(f.path == "schemas/orders/orders.avsc");
  f.folder = "../etc";
  assert(failsWith(DmsErrorKind.invalid, () { f.validate(); }));
  assert(baseFileName("C:\\tmp\\a.json") == "a.json" && baseFileName("/x/y/b.txt") == "b.txt");
  assert(normalizeFolder(" /a//b/ ") == "a/b" && normalizeFolder("") == "");
  assert(mimeTypeOf("Orders.PROTO") == "text/plain" && mimeTypeOf("orders.avsc") == "application/json" && mimeTypeOf("Orders.WSDL") == "application/xml" && mimeTypeOf("x.bin") == "application/octet-stream");
  f.folder = "schemas/orders";
  f.mimeType = "application/json";
  assert(f.matches("") && f.matches(" ORDERS ") && f.matches("schemas/") && f.matches("json"));
  assert(!f.matches("invoice"));
  assert(mimeTypeOf("Offer.DOCX").startsWith("application/vnd.openxmlformats"));
}
