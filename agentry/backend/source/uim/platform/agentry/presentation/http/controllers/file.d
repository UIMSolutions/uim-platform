/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Upload and download of stored files. The metadata is served by the generic
/// ResourceController of the same path.
///
///   POST {base}/files               multipart/form-data: file, folder?, description?, applicationId?
///   GET  {base}/files/:id/content   the bytes, always as attachment
module uim.platform.agentry.presentation.http.controllers.file;

import std.file : getSize, read;
import uim.platform.agentry;

mixin(ShowModule!());

@safe:

class FileController {
  protected IManageFiles files;
  protected string basePath;

  this(IManageFiles files, string apiPath) {
    this.files = files;
    this.basePath = apiPath.stripRight("/") ~ "/files";
  }

  /// Register before the ResourceController: POST must not reach it.
  void registerRoutes(URLRouter router) {
    router.post(basePath, &upload);
    router.get(basePath ~ "/:id/content", &download);
  }

  void upload(HTTPServerRequest req, HTTPServerResponse res) {
    auto caller = identityOf(req);
    FileUpload u;
    if (!readUpload(req, files.maxFileBytes, u))
      return writeErrorBody(res, 400, "InvalidUpload", "Send multipart/form-data with the field 'file'");
    u.tenantId = caller.tenantId;
    auto r = files.upload(u, caller.userId);
    if (!r.isSuccess)
      return writeErrorBody(res, httpStatusOf(r), "Rejected", r.message);
    res.headers["Location"] = basePath ~ "/" ~ r.id;
    res.writeJsonBody(successResponse(r.message, 201, entityToPayload(files.get(caller.tenantId, r.id))), 201);
  }

  void download(HTTPServerRequest req, HTTPServerResponse res) {
    auto caller = identityOf(req);
    auto id = req.params["id"];
    auto content = files.content(caller.tenantId, id);
    if (content is null)
      return writeErrorBody(res, 404, "NotFound", "File not found");
    writeAttachment(res, files.get(caller.tenantId, id), content);
  }
}

/// vibe.d parses a form at the first access and throws if it is malformed or
/// a file name contains a path.
bool isReadableForm(HTTPServerRequest req) @trusted {
  try {
    cast(void) req.files.length;
    return true;
  } catch (Exception)
    return false;
}

/// Read the upload of a multipart form; false if it has no file. A file over
/// maxBytes is not loaded: one byte more is enough for the use case to refuse it.
bool readUpload(HTTPServerRequest req, long maxBytes, ref FileUpload u) @trusted {
  if (!isReadableForm(req))
    return false;
  auto part = "file" in req.files;
  if (part is null || part.filename.name.length == 0)
    return false;
  auto path = part.tempPath.toString;
  u.name = part.filename.name;
  u.folder = req.form.get("folder", "");
  u.description = req.form.get("description", "").strip;
  auto application = req.form.get("applicationId", "").strip;
  if (application.length)
    u.applicationId = MobileApplicationId(application);
  u.content = cast(const(ubyte)[]) read(path, cast(size_t) min(getSize(path), maxBytes + 1));
  return true;
}

/// Always a download and never sniffed: a stored file must not run as a page of this origin.
void writeAttachment(HTTPServerResponse res, const StoredFile f, immutable(ubyte)[] content) @trusted {
  import std.uri : encodeComponent;

  auto ascii = f.name.map!(c => c >= 0x20 && c < 0x7f && c != '"' && c != '\\' ? cast(char) c : '_').to!string;
  res.headers["Content-Disposition"] = `attachment; filename="` ~ ascii ~ `"; filename*=UTF-8''` ~ encodeComponent(f.name);
  res.headers["X-Content-Type-Options"] = "nosniff";
  res.headers["Cache-Control"] = "no-store";
  res.writeBody(content, f.mimeType);
}
