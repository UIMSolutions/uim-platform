/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Upload and download of the file storage. Lists, metadata, changes and
/// deletions are served by the REST and OData adapters (entity set Files).
///
///   POST <root>/files               multipart/form-data: file, folder?, description?, instanceId?
///   GET  <root>/files/:id/content   the bytes, always as attachment
module uim.platform.service_manager.presentation.http.controllers.files;

import std.file : getSize, read;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

class FileController {
  protected ODataEngine engine;
  protected IManageFiles files;
  protected SecuritySetup security;
  protected string root;

  this(ODataEngine engine, IManageFiles files, SecuritySetup security, string restPath) {
    this.engine = engine;
    this.files = files;
    this.security = security;
    this.root = "/" ~ restPath.strip("/") ~ "/files";
  }

  /// Register before the REST controller: POST must not reach it.
  void registerRoutes(URLRouter router) {
    router.post(root, &upload);
    router.get(root ~ "/:id/content", &download);
  }

  /// False: 401 has been answered.
  protected bool authenticated(HTTPServerRequest req, HTTPServerResponse res, out RequestContext ctx) {
    ctx = security.resolve(req, "rest");
    if (!security.requireAuthentication || ctx.authenticated)
      return true;
    writeErrorBody(res, 401, "Unauthorized", localizedMessage(new Exception("A valid bearer token is required")));
    return false;
  }

  protected void refuse(HTTPServerResponse res, ServiceManagerException e) {
    writeErrorBody(res, statusOf(e.kind), codeOf(e.kind), localizedMessage(e));
  }

  void upload(HTTPServerRequest req, HTTPServerResponse res) {
    RequestContext ctx;
    if (!authenticated(req, res, ctx))
      return;
    try {
      auto caller = security.callerOf(ctx);
      caller.require(writeScope); // before the body is read
      auto f = files.upload(readUpload(req, tenantOf(ctx), caller, files.maxFileBytes));
      res.headers["Location"] = root ~ "/" ~ f.id.value;
      res.headers["Cache-Control"] = "no-store";
      res.writeJsonBody(engine.read(ctx, "Files", f.id.value), 201);
    } catch (ServiceManagerException e)
      refuse(res, e);
  }

  void download(HTTPServerRequest req, HTTPServerResponse res) {
    RequestContext ctx;
    if (!authenticated(req, res, ctx))
      return;
    try {
      auto caller = security.callerOf(ctx);
      auto id = StoredFileId(req.params["id"]);
      auto bytes = files.content(tenantOf(ctx), id, caller);
      writeAttachment(res, files.get(tenantOf(ctx), id, caller), bytes);
    } catch (ServiceManagerException e)
      refuse(res, e);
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

/// The upload of a multipart form; throws invalid if it has no file. A file
/// over maxBytes is not loaded: one byte more is enough for the use case to refuse it.
FileUpload readUpload(HTTPServerRequest req, TenantId tenant, Caller caller, long maxBytes) @trusted {
  auto part = isReadableForm(req) ? "file" in req.files : null;
  if (part is null || part.filename.name.length == 0)
    throw ServiceManagerException.invalid("error.fileMissing");
  FileInput input;
  input.name = part.filename.name;
  input.folder = req.form.get("folder", "");
  input.description = req.form.get("description", "");
  input.instanceId = req.form.get("instanceId", "");
  auto path = part.tempPath.toString;
  return FileUpload(tenant, caller, input, cast(const(ubyte)[]) read(path, cast(size_t) min(getSize(path), maxBytes + 1)));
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
