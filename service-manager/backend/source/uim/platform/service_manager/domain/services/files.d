/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Rules of the file storage: names, folders and content types.
module uim.platform.service_manager.domain.services.files;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

/// Longest file name and longest folder (bytes).
enum size_t maxFilePathLength = 200;

/// The name without the path that some browsers and clients send.
string baseFileName(string name) {
  auto cut = max(name.lastIndexOf('/'), name.lastIndexOf('\\'));
  return name[cut + 1 .. $].strip;
}

/// "/a//b/ " → "a/b"
string normalizeFolder(string folder) {
  return folder.replace("\\", "/").split("/").map!(s => s.strip).filter!(s => s.length > 0).join("/");
}

/// Is a (normalized) folder with a name acceptable?
bool isValidFilePath(string name, string folder) {
  import std.utf : validate, UTFException;

  try {
    validate(name);
    validate(folder);
  } catch (UTFException)
    return false;
  if (name.length == 0 || name.length > maxFilePathLength || folder.length > maxFilePathLength)
    return false;
  if ((name ~ folder).any!(c => c < 0x20 || c == 0x7f) || name.canFind('/') || name.canFind('\\'))
    return false;
  return !(folder.split("/") ~ name).any!(s => s == "." || s == "..");
}

void requireFilePath(string name, string folder) {
  if (!isValidFilePath(name, folder)) {
    import std.encoding : sanitize;

    auto path = (folder.length ? folder ~ "/" : "") ~ name;
    throw ServiceManagerException.invalid("error.filePath", (() @trusted => sanitize(path))(), maxFilePathLength.to!string);
  }
}

/// The type is derived from the name; what a client claims is not trusted.
string mimeTypeOf(string name) {
  auto dot = name.lastIndexOf('.');
  switch (dot < 0 ? "" : name[dot + 1 .. $].toLower) {
  case "txt", "log", "md", "properties":
    return "text/plain; charset=UTF-8";
  case "csv":
    return "text/csv; charset=UTF-8";
  case "json":
    return "application/json";
  case "yaml", "yml":
    return "application/yaml";
  case "xml":
    return "application/xml";
  case "pem", "crt", "cer":
    return "application/x-pem-file";
  case "pdf":
    return "application/pdf";
  case "png":
    return "image/png";
  case "jpg", "jpeg":
    return "image/jpeg";
  case "gif":
    return "image/gif";
  case "webp":
    return "image/webp";
  case "zip":
    return "application/zip";
  case "gz", "tgz":
    return "application/gzip";
  case "xlsx":
    return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
  case "docx":
    return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
  default: // also html, svg, js: nothing a browser would run
    return "application/octet-stream";
  }
}

/// "1.5 MB"
string formatBytes(long bytes) {
  if (bytes < 1024)
    return bytes.to!string ~ " B";
  double value = bytes;
  string unit;
  foreach (u; ["KB", "MB", "GB", "TB"]) {
    value /= 1024;
    unit = u;
    if (value < 1024)
      break;
  }
  return format("%.1f", value).chomp(".0") ~ " " ~ unit;
}

///
unittest {
  assert(baseFileName("C:\\tmp\\a.txt") == "a.txt" && baseFileName("x/y/b.md ") == "b.md" && baseFileName("c") == "c");
  assert(normalizeFolder(" /a//b\\c/ ") == "a/b/c" && normalizeFolder("/") == "");
  assert(isValidFilePath("a.txt", "x/y") && isValidFilePath("日本語.pdf", ""));
  foreach (bad; ["", ".", "..", "a/b", "a\nb", "\xff"])
    assert(!isValidFilePath(bad, ""));
  assert(!isValidFilePath("a", "x/../y") && !isValidFilePath('a'.repeatText(201), ""));
  assert(failsWith(ServiceManagerErrorKind.invalid, () { requireFilePath("\xff", "x"); }));
  assert(mimeTypeOf("a.PNG") == "image/png" && mimeTypeOf("page.html") == "application/octet-stream" && mimeTypeOf("x") == "application/octet-stream");
  assert(formatBytes(0) == "0 B" && formatBytes(1536) == "1.5 KB" && formatBytes(20 * 1024 * 1024) == "20 MB");
}

version (unittest) private string repeatText(char c, size_t n) {
  import std.array : replicate;

  return [c].idup.replicate(n);
}
