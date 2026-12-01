/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Document formats, MIME types and the content of documents (Base64 text,
/// decoded size, SHA-256 checksum).
module uim.platform.print.domain.services.formats;

import std.base64 : Base64;
import std.digest : toHexString, LetterCase;
import std.digest.sha : sha256Of;
import uim.platform.print;

mixin(ShowModule!());

@safe:

/// Format → typical MIME type (compile-time table: no module constructor).
private enum string[2][] mimeByFormat = [
    ["pdf", "application/pdf"], ["postscript", "application/postscript"], ["pcl", "application/vnd.hp-pcl"],
    ["zpl", "application/vnd.zebra-zpl"], ["png", "image/png"], ["jpeg", "image/jpeg"], ["tiff", "image/tiff"],
    ["text", "text/plain"], ["html", "text/html"], ["raw", "application/octet-stream"]
  ];

/// "type/subtype" with token characters (parameters after ';' allowed).
bool isValidMimeType(string mime) pure {
  auto m = mime.strip;
  auto semicolon = m.indexOf(';');
  if (semicolon >= 0)
    m = m[0 .. semicolon].strip;
  auto slash = m.indexOf('/');
  if (slash <= 0 || slash == m.length - 1 || m.length > 127 || m.count('/') != 1)
    return false;
  foreach (c; m) {
    auto ok = (c >= 'a' && c <= 'z') || (c >= 'A' && c <= 'Z') || (c >= '0' && c <= '9') || "/.+-_".canFind(c);
    if (!ok)
      return false;
  }
  return true;
}

/// The typical MIME type of a format.
string mimeTypeOf(DocumentFormat f) {
  foreach (pair; mimeByFormat)
    if (pair[0] == cast(string) f)
      return pair[1];
  return "application/octet-stream";
}

/// The format of a MIME type or (for unknown or generic types) the file name; raw if unknown.
DocumentFormat formatOf(string mimeType, string fileName = "") @trusted {
  auto m = mimeType.strip.toLower;
  auto semicolon = m.indexOf(';');
  if (semicolon >= 0)
    m = m[0 .. semicolon].strip;
  if (m != "application/octet-stream") // generic: the file name tells more
    foreach (pair; mimeByFormat)
      if (pair[1] == m)
        return pair[0].to!DocumentFormat;
  if (m == "application/x-zpl" || m == "text/x-zpl")
    return DocumentFormat.zpl;
  if (m == "image/jpg")
    return DocumentFormat.jpeg;
  if (m.startsWith("text/"))
    return DocumentFormat.text;
  auto name = fileName.toLower;
  foreach (pair; [
      ["pdf", ".pdf"], ["postscript", ".ps"], ["pcl", ".pcl"], ["zpl", ".zpl"], ["png", ".png"], ["jpeg", ".jpg"],
      ["jpeg", ".jpeg"], ["tiff", ".tif"], ["tiff", ".tiff"], ["text", ".txt"], ["html", ".html"]
    ])
    if (name.endsWith(pair[1]))
      return pair[0].to!DocumentFormat;
  return DocumentFormat.raw;
}

/// Decoded content facts.
struct ContentFacts {
  long sizeBytes;
  string checksum; /// "sha256:<hex>"
}

/// Validate Base64 content (whitespace is ignored) and compute its facts.
ContentFacts inspectContent(string base64, size_t maxBytes) @trusted {
  auto compact = base64.filter!(c => c != ' ' && c != '\n' && c != '\r' && c != '\t').array.to!string;
  if (compact.length == 0)
    return ContentFacts.init;
  if (compact.length / 4 * 3 > maxBytes + 3)
    throw PrtException.invalid("error.documentTooLarge", maxBytes.to!string);
  ubyte[] bytes;
  try
    bytes = Base64.decode(compact);
  catch (Exception)
    throw PrtException.invalid("error.invalidBase64");
  if (bytes.length > maxBytes)
    throw PrtException.invalid("error.documentTooLarge", maxBytes.to!string);
  return ContentFacts(bytes.length, sha256Text(bytes));
}

/// Base64 without whitespace (stored form).
string compactBase64(string base64) @trusted {
  return base64.filter!(c => c != ' ' && c != '\n' && c != '\r' && c != '\t').array.to!string;
}

/// "sha256:<hex>" of bytes.
string sha256Text(const(ubyte)[] bytes) @trusted {
  return "sha256:" ~ toHexString!(LetterCase.lower)(sha256Of(bytes)).idup;
}

/// The decoded content.
ubyte[] decodeContent(string base64) @trusted {
  return Base64.decode(compactBase64(base64));
}

///
unittest {
  assert(isValidMimeType("application/pdf") && isValidMimeType("text/plain; charset=utf-8"));
  assert(!isValidMimeType("pdf") && !isValidMimeType("a/b/c") && !isValidMimeType("/x"));
  assert(formatOf("application/pdf") == DocumentFormat.pdf && formatOf("image/jpg") == DocumentFormat.jpeg);
  assert(formatOf("application/octet-stream", "label.zpl") == DocumentFormat.zpl);
  assert(formatOf("text/csv") == DocumentFormat.text && mimeTypeOf(DocumentFormat.zpl) == "application/vnd.zebra-zpl");
  auto facts = inspectContent("aGVsbG8=", 100); // "hello"
  assert(facts.sizeBytes == 5 && facts.checksum == "sha256:2cf24dba5fb0a30e26e83b2ac5b9e29e1b161e5c1fa7425e73043362938b9824");
  assert(failsWith(PrtErrorKind.invalid, () { inspectContent("not base64!", 100); }));
  assert(failsWith(PrtErrorKind.invalid, () { inspectContent("aGVsbG8=", 4); }));
  assert(decodeContent("aGVs\nbG8=") == cast(const(ubyte)[]) "hello");
}
