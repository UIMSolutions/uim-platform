/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Reading uploaded files from HTTP requests (REST and web interface):
///   multipart/form-data   the part "file" (other fields come with req.form)
///   any other type        the raw body; name and folder from the query
module uim.platform.situation_automation.presentation.http.uploads;

import vibe.http.server : HTTPServerRequest;
import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

struct UploadedFile {
  string name;
  string contentType;
  ubyte[] content;
  bool present;
}

/// The uploaded file of a request (present = false if there is none).
UploadedFile readUpload(HTTPServerRequest req, size_t maxBytes) @trusted {
  import std.file : getSize, read;
  import vibe.stream.operations : readAll;

  UploadedFile u;
  auto type = req.headers.get("Content-Type", "");
  if (type.startsWith("multipart/form-data")) {
    auto part = "file" in req.files;
    if (part is null)
      return u;
    auto path = part.tempPath.toString;
    if (maxBytes > 0 && getSize(path) > maxBytes)
      throw SituationAutomationException.ruleViolation("rule.fileTooLarge", getSize(path).to!string, maxBytes.to!string);
    u.name = part.filename.name;
    u.contentType = part.headers.get("Content-Type", "");
    u.content = cast(ubyte[]) read(path);
    u.present = true;
    return u;
  }
  u.name = req.query.get("name", "");
  u.contentType = type.length ? type : "";
  u.content = req.bodyReader.readAll(maxBytes > 0 ? maxBytes + 1 : size_t.max);
  if (maxBytes > 0 && u.content.length > maxBytes)
    throw SituationAutomationException.ruleViolation("rule.fileTooLarge", u.content.length.to!string, maxBytes.to!string);
  u.present = u.content.length > 0 || u.name.length > 0;
  return u;
}

/// Content-Disposition with an ASCII fallback and the UTF-8 name (RFC 6266 / 5987).
string contentDisposition(string name, bool inline) {
  import std.uri : encodeComponent;

  string ascii;
  foreach (dchar c; name)
    ascii ~= (c >= 0x20 && c < 0x7f && c != '"' && c != '\\') ? cast(char) c : '_';
  return (inline ? "inline" : "attachment") ~ "; filename=\"" ~ ascii ~ "\"; filename*=UTF-8''" ~ encodeComponent(name);
}

///
unittest {
  assert(contentDisposition("a.txt", false) == "attachment; filename=\"a.txt\"; filename*=UTF-8''a.txt");
  assert(contentDisposition("Bericht ä.pdf", true).startsWith("inline; filename=\"Bericht _.pdf\""));
}
