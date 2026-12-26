/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Multipart uploads and attachments, shared by REST and the web console.
module uim.platform.kyma.presentation.http.uploads;

import std.file : getSize, read;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import uim.platform.kyma;

mixin(ShowModule!());

@safe:

/// Store the form field "file" with the fields folder and description. At most
/// one byte more than allowed is read: enough for the use case to refuse it.
StoredFile receiveUpload(HTTPServerRequest req, KymaCaller caller, IManageFilesUseCase files) @trusted {
  FileSpec spec;
  const(ubyte)[] content;
  try {
    auto part = "file" in req.files; // parses the form; throws if it is malformed
    if (part !is null) {
      auto path = part.tempPath.toString;
      spec.name = part.filename.name;
      content = cast(const(ubyte)[]) read(path, cast(size_t) min(getSize(path), files.maxFileBytes + 1));
    }
    spec.folder = req.form.get("folder", "");
    spec.description = req.form.get("description", "");
  } catch (Exception e)
    throw new ResourceError(400, "InvalidUpload", "The form cannot be read: " ~ e.msg);
  if (spec.name.length == 0)
    throw new ResourceError(400, "InvalidUpload", "Send multipart/form-data with the field 'file'");
  return files.upload(caller, spec, content);
}

/// Always a download and never sniffed: a stored file must not run as a page of
/// this origin.
void writeAttachment(HTTPServerResponse res, const StoredFile file, immutable(ubyte)[] content) @trusted {
  import std.uri : encodeComponent;

  auto ascii = file.name.map!(c => c >= 0x20 && c < 0x7f && c != '"' && c != '\\' ? cast(char) c : '_').to!string;
  res.headers["Content-Disposition"] = `attachment; filename="` ~ ascii ~ `"; filename*=UTF-8''`
    ~ encodeComponent(file.name).replace("'", "%27");
  res.headers["X-Content-Type-Options"] = "nosniff";
  res.headers["Cache-Control"] = "no-store";
  res.writeBody(content, file.mimeType);
}
