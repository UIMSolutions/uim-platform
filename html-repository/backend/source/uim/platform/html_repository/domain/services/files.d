/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Pure rules of the file storage: file names, folders, content types,
/// checksums and which content types a browser may show inline.
module uim.platform.html_repository.domain.services.files;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

enum size_t maxFileNameLength = 255;
enum size_t maxFolderLength = 512;

/// A file name without path, control characters or reserved names.
bool isValidFileName(string name) pure {
  if (name.length == 0 || name.length > maxFileNameLength || name != name.strip)
    return false;
  if (name == "." || name == "..")
    return false;
  foreach (dchar c; name)
    if (c < 0x20 || c == 0x7f || c == '/' || c == '\\' || c == ':' || c == '*' || c == '?' || c == '"'
      || c == '<' || c == '>' || c == '|')
      return false;
  return true;
}

void requireFileName(string name) {
  if (name.strip.length == 0)
    throw HtmlRepositoryException.invalid("error.required", "@field.fileName");
  if (!isValidFileName(name))
    throw HtmlRepositoryException.invalid("error.fileName", name);
}

/// "" or segments of valid file names separated by "/".
bool isValidFolder(string folder) pure {
  if (folder.length == 0)
    return true;
  if (folder.length > maxFolderLength)
    return false;
  foreach (segment; folder.split("/"))
    if (!isValidFileName(segment))
      return false;
  return true;
}

void requireFolder(string folder) {
  if (!isValidFolder(folder))
    throw HtmlRepositoryException.invalid("error.folder", folder);
}

/// "/a//b/ " → "a/b" (empty segments and surrounding blanks dropped).
string normalizeFolder(string folder) pure {
  return folder.strip.replace("\\", "/").split("/").map!(s => s.strip).filter!(s => s.length > 0).join("/");
}

/// The last segment of a client supplied path ("C:\\x\\a.txt" → "a.txt").
string baseFileName(string path) pure {
  auto p = path.strip.replace("\\", "/");
  auto slash = p.lastIndexOf('/');
  return (slash >= 0 ? p[slash + 1 .. $] : p).strip;
}

/// type "/" subtype with token characters, optional parameters.
bool isValidContentType(string contentType) pure {
  auto main = contentType.split(";")[0].strip;
  auto slash = main.indexOf('/');
  if (slash <= 0 || slash == cast(ptrdiff_t) main.length - 1)
    return false;
  foreach (c; main)
    if (!((c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || "!#$&-^_.+/".canFind(c)))
      return false;
  return true;
}

/// The content type of a file name (by extension), else application/octet-stream.
string contentTypeOf(string name) pure {
  static immutable string[string] types = [
      "txt": "text/plain", "csv": "text/csv", "md": "text/markdown", "json": "application/json",
      "xml": "application/xml", "yaml": "application/yaml", "yml": "application/yaml", "pdf": "application/pdf",
      "png": "image/png", "jpg": "image/jpeg", "jpeg": "image/jpeg", "gif": "image/gif", "webp": "image/webp",
      "svg": "image/svg+xml", "zip": "application/zip", "gz": "application/gzip", "tar": "application/x-tar",
      "docx": "application/vnd.openxmlformats-officedocument.wordprocessingml.document",
      "xlsx": "application/vnd.openxmlformats-officedocument.spreadsheetml.sheet",
      "pptx": "application/vnd.openxmlformats-officedocument.presentationml.presentation",
      "pem": "application/x-pem-file", "crt": "application/x-x509-ca-cert", "log": "text/plain",
      // static web content
      "html": "text/html; charset=utf-8", "htm": "text/html; charset=utf-8", "css": "text/css; charset=utf-8",
      "js": "application/javascript; charset=utf-8", "mjs": "application/javascript; charset=utf-8",
      "map": "application/json", "properties": "text/plain; charset=utf-8", "ico": "image/x-icon",
      "woff": "font/woff", "woff2": "font/woff2", "ttf": "font/ttf", "otf": "font/otf", "eot": "application/vnd.ms-fontobject",
      "webmanifest": "application/manifest+json", "wasm": "application/wasm", "avif": "image/avif",
      "mp4": "video/mp4", "webm": "video/webm", "mp3": "audio/mpeg"
    ];
  auto dot = name.lastIndexOf('.');
  if (dot < 0 || dot == cast(ptrdiff_t) name.length - 1)
    return "application/octet-stream";
  if (auto t = name[dot + 1 .. $].toLower in types)
    return *t;
  return "application/octet-stream";
}

/// Content types a browser may render inline without running scripts of the
/// file (SVG, HTML and XML are always downloaded).
bool isInlineSafe(string contentType) pure {
  auto t = contentType.split(";")[0].strip.toLower;
  return ["text/plain", "text/csv", "application/pdf", "image/png", "image/jpeg", "image/gif", "image/webp",
    "application/json"].canFind(t);
}

/// Content types worth compressing and caching as text.
bool isTextContent(string contentType) pure {
  auto t = contentType.split(";")[0].strip.toLower;
  return t.startsWith("text/") || ["application/javascript", "application/json", "application/xml", "image/svg+xml",
    "application/manifest+json", "application/yaml"].canFind(t);
}

/// Lowercase hex SHA-256 of the content.
string sha256Hex(const(ubyte)[] data) @trusted {
  import std.digest : toHexString, LetterCase;
  import std.digest.sha : sha256Of;

  return toHexString!(LetterCase.lower)(sha256Of(data)).idup;
}

/// "1.5 MB" style size for UIs and messages.
string humanSize(long bytes) {
  if (bytes < 1024)
    return bytes.to!string ~ " B";
  enum string[] units = ["KB", "MB", "GB", "TB"];
  double v = bytes;
  size_t u;
  do {
    v /= 1024;
    u++;
  } while (v >= 1024 && u < units.length);
  return format("%.1f %s", v, units[u - 1]);
}

///
unittest {
  assert(isValidFileName("a b.txt") && !isValidFileName("a/b") && !isValidFileName("..") && !isValidFileName(" a"));
  assert(!isValidFileName("x\ny") && !isValidFileName(""));
  assert(isValidFolder("") && isValidFolder("a/b") && !isValidFolder("a/../b") && !isValidFolder("a//b"));
  assert(normalizeFolder(" /a//b/ ") == "a/b" && normalizeFolder("\\x\\y") == "x/y");
  assert(baseFileName("C:\\tmp\\a.txt") == "a.txt" && baseFileName("/x/y.pdf") == "y.pdf");
  assert(isValidContentType("text/plain; charset=utf-8") && !isValidContentType("text") && !isValidContentType("a b/c"));
  assert(contentTypeOf("index.html") == "text/html; charset=utf-8" && isTextContent(contentTypeOf("a.js")) && !isTextContent("image/png"));
  assert(contentTypeOf("A.PDF") == "application/pdf" && contentTypeOf("x") == "application/octet-stream");
  assert(isInlineSafe("image/png") && !isInlineSafe("image/svg+xml") && !isInlineSafe("text/html"));
  assert(sha256Hex(cast(const(ubyte)[]) "abc") == "ba7816bf8f01cfea414140de5dae2223b00361a396177a9cb410ff61f20015ad");
  assert(humanSize(10) == "10 B" && humanSize(1536) == "1.5 KB" && humanSize(3 * 1024 * 1024) == "3.0 MB");
}
