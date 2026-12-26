/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Rules for the names, folders and types of stored files.
module uim.platform.agentry.domain.services.files;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

enum size_t maxFileNameLength = 200;

/// The name without the path that some browsers and clients send.
string baseFileName(string name) {
  auto cut = max(name.lastIndexOf('/'), name.lastIndexOf('\\'));
  return name[cut + 1 .. $].strip;
}

/// "/a//b/ " → "a/b"
string normalizeFolder(string folder) {
  return folder.replace("\\", "/").split("/").map!(s => s.strip).filter!(s => s.length > 0).join("/");
}

/// Why a name or a (normalized) folder is not acceptable, "" if it is.
string filePathProblem(string name, string folder) {
  import std.utf : validate;

  try {
    validate(name);
    validate(folder);
  } catch (Exception)
    return "the file name or folder is not valid UTF-8";
  if (name.length == 0)
    return "a file name is required";
  if (name.length > maxFileNameLength || folder.length > maxFileNameLength)
    return "the file name or folder is too long";
  if ((name ~ folder).any!(c => c < 0x20 || c == 0x7f))
    return "the file name or folder contains control characters";
  if (name.canFind('/') || name.canFind('\\') || (folder.split("/") ~ name).any!(s => s == "." || s == ".."))
    return "the file name or folder must not contain path operators";
  return "";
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
  case "xml":
    return "application/xml";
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
  case "gz":
    return "application/gzip";
  case "apk":
    return "application/vnd.android.package-archive";
  case "xlsx":
    return "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet";
  case "docx":
    return "application/vnd.openxmlformats-officedocument.wordprocessingml.document";
  default:
    return "application/octet-stream";
  }
}

///
unittest {
  mixin(ShowTest!("file rules"));

  assert(baseFileName("C:\\tmp\\a.txt") == "a.txt" && baseFileName("x/y/b.md ") == "b.md" && baseFileName("c") == "c");
  assert(normalizeFolder(" /a//b\\c/ ") == "a/b/c" && normalizeFolder("/") == "");
  assert(filePathProblem("a.txt", "x/y") == "" && filePathProblem("日本語.pdf", "") == "");
  foreach (bad; ["", ".", "..", "a/b", "a\nb", "\xff"])
    assert(filePathProblem(bad, "").length);
  assert(filePathProblem("a", "x/../y").length && filePathProblem("a".replicate(201), "").length);
  assert(mimeTypeOf("a.PNG") == "image/png" && mimeTypeOf("page.html") == "application/octet-stream" && mimeTypeOf("x") == "application/octet-stream");
}
