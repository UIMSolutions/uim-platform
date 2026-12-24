/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A file of the file storage: the metadata lives in the document store,
/// the content in the file content storage (memory or file system) under
/// its storage key. The SHA-256 checksum detects changed or damaged content.
module uim.platform.datasphere_composer.domain.entities.stored_file;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// Most characters of a file name and of a folder path.
enum size_t maxFileNameLength = 255;
enum size_t maxFolderLength = 512;

struct StoredFile {
  mixin TenantEntity!StoredFileId;

  string name; /// file name shown and used for downloads ("report.csv")
  string folder; /// virtual folder ("" = root, "imports/2026")
  string description;
  string contentType = "application/octet-stream";
  long size; /// bytes
  string checksum; /// SHA-256 of the content, lowercase hex
  string storageKey; /// key of the content in the file content storage

  void validate() const {
    requireId(id.value, "id");
    requireFileName(name);
    requireFolder(folder);
    requireMaxLength(description, 1000, "description");
    requireContentType(contentType);
    if (size < 0)
      throw ComposerException.invalid("error.range", "@field.size", "0", long.max.to!string);
    if (checksum.length != 64)
      throw ComposerException.invalid("error.required", "@field.checksum");
    requireId(storageKey, "storageKey");
  }
}

/// A file name: no path separators, no control characters, not "." or "..".
void requireFileName(string name) {
  requireText(name, "fileName");
  requireMaxLength(name, maxFileNameLength, "fileName");
  if (name == "." || name == ".." || name.strip != name || name.any!(c => c == '/' || c == '\\' || c < 0x20 || c == 0x7F))
    throw ComposerException.invalid("error.fileName", name);
}

/// A folder path: segments separated by "/", each a valid file name.
void requireFolder(string folder) {
  if (folder.length == 0)
    return;
  requireMaxLength(folder, maxFolderLength, "folder");
  foreach (segment; folder.split("/"))
    if (segment.length == 0 || segment == "." || segment == ".." || segment.any!(c => c == '\\' || c < 0x20 || c == 0x7F))
      throw ComposerException.invalid("error.folder", folder);
}

/// "type/subtype" with optional parameters ("text/csv; charset=utf-8").
void requireContentType(string contentType) {
  auto main = contentType.split(";")[0].strip;
  auto slash = main.indexOf('/');
  if (slash <= 0 || slash == main.length - 1 || main.length > 127 || contentType.length > 255
    || main.any!(c => c <= ' ' || c == '"' || c == '\\' || c >= 0x7F))
    throw ComposerException.invalid("error.invalidValue", "@field.contentType", contentType, "type/subtype");
}

/// "/a//b/ " → "a/b" (trimmed, no empty segments).
string normalizeFolder(string folder) {
  return folder.strip.split("/").map!(s => s.strip).filter!(s => s.length > 0).join("/");
}

/// The file name without directories a browser may send ("C:\\x\\a.txt" → "a.txt").
string baseFileName(string name) {
  auto n = name.strip;
  auto cut = max(n.lastIndexOf('/'), n.lastIndexOf('\\'));
  return cut >= 0 ? n[cut + 1 .. $].strip : n;
}

/// The content type of a file name by its extension (default: binary).
string contentTypeFor(string name) {
  enum string[string] types = [
      "txt": "text/plain; charset=utf-8", "csv": "text/csv; charset=utf-8", "tsv": "text/tab-separated-values",
      "json": "application/json", "xml": "application/xml", "yaml": "application/yaml", "yml": "application/yaml",
      "md": "text/markdown; charset=utf-8", "html": "text/html; charset=utf-8", "pdf": "application/pdf",
      "png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "gif": "image/gif", "svg": "image/svg+xml",
      "webp": "image/webp", "zip": "application/zip", "gz": "application/gzip",
      "xlsx": "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
      "docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
      "pptx": "application/vnd.openxmlformats-officedocument.presentationml.presentation",
      "parquet": "application/vnd.apache.parquet"
    ];
  auto dot = name.lastIndexOf('.');
  if (dot >= 0)
    if (auto t = name[dot + 1 .. $].toLower in types)
      return *t;
  return "application/octet-stream";
}

/// Content types a browser may show inline without risk (no HTML, no SVG scripts).
bool isInlineSafe(string contentType) {
  auto main = contentType.split(";")[0].strip.toLower;
  return ["text/plain", "text/csv", "application/json", "application/pdf", "image/png", "image/jpeg", "image/gif",
    "image/webp"].canFind(main);
}

/// "1536" → "1.5 KB" (binary units, one decimal).
string formatFileSize(long bytes) {
  import std.format : format;

  enum string[] units = ["B", "KB", "MB", "GB", "TB"];
  double v = bytes;
  size_t u;
  while (v >= 1024 && u + 1 < units.length) {
    v /= 1024;
    u++;
  }
  return u == 0 ? bytes.to!string ~ " B" : format("%.1f %s", v, units[u]);
}

///
unittest {
  StoredFile f;
  f.id = StoredFileId("f1");
  f.name = "report.csv";
  f.contentType = "text/csv; charset=utf-8";
  f.size = 3;
  f.checksum = "a".replicate(64);
  f.storageKey = "f1";
  f.validate();
  f.folder = "imports/2026";
  f.validate();
  foreach (bad; ["../x", "a//b", "a/./b"]) {
    f.folder = bad;
    assert(failsWith(ComposerErrorKind.invalid, () { f.validate(); }), bad);
  }
  f.folder = "";
  foreach (bad; ["a/b", "..", " x", "a\tb", ""]) {
    f.name = bad;
    assert(failsWith(ComposerErrorKind.invalid, () { f.validate(); }), bad);
  }
  f.name = "ok.txt";
  f.contentType = "nonsense";
  assert(failsWith(ComposerErrorKind.invalid, () { f.validate(); }));
  assert(normalizeFolder(" /a// b /") == "a/b" && normalizeFolder("") == "");
  assert(baseFileName(`C:\temp\a.txt`) == "a.txt" && baseFileName("x/y/z.pdf") == "z.pdf");
  assert(contentTypeFor("A.CSV") == "text/csv; charset=utf-8" && contentTypeFor("x") == "application/octet-stream");
  assert(isInlineSafe("image/png") && !isInlineSafe("text/html; charset=utf-8") && !isInlineSafe("image/svg+xml"));
  assert(formatFileSize(512) == "512 B" && formatFileSize(1536) == "1.5 KB" && formatFileSize(5 * 1024 * 1024) == "5.0 MB");
}
