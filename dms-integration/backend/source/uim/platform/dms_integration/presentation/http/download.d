/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Sending a stored file to the browser (REST and the web console).
module uim.platform.dms_integration.presentation.http.download;

import vibe.http.server : HTTPServerResponse;
import uim.platform.dms_integration;

mixin(ShowModule!());

@safe:

/// The bytes as attachment; the stored (detected) MIME type, never sniffed
/// by the browser.
void writeFileDownload(HTTPServerResponse res, const StoredFile f, immutable(ubyte)[] bytes) @trusted {
  import std.uri : encodeComponent;

  auto ascii = f.name.map!(c => c >= 0x20 && c < 0x7f && c != '"' && c != '\\' ? cast(char) c : '_').array.idup;
  res.headers["Content-Disposition"] = "attachment; filename=\"" ~ ascii ~ "\"; filename*=UTF-8''"
    ~ encodeComponent(f.name);
  res.headers["X-Content-Type-Options"] = "nosniff";
  res.headers["Cache-Control"] = "no-store";
  res.writeBody(bytes, f.mimeType.length ? f.mimeType : "application/octet-stream");
}

/// The content of a document or version as attachment.
void writeContentDownload(HTTPServerResponse res, const ContentResult c) {
  StoredFile f;
  f.name = c.fileName.length ? c.fileName : "content.bin";
  f.mimeType = c.mimeType;
  writeFileDownload(res, f, c.content);
}
