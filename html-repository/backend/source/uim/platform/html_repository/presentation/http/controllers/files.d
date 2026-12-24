/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// REST API of the files of application versions under <root>/html-repository:
///
///   POST   /versions/{id}/files       multipart/form-data (file, path?) or the raw
///                                     body with ?path=… → 201 (replaces a file of the same path)
///   POST   /versions/{id}/archive     a ZIP archive (raw body or multipart "file"),
///                                     ?root=… folder to extract ("" = the common top folder) → 201
///   GET    /files/{id}/content        the bytes (attachment; ?inline=true for safe types)
///   GET    /files/usage               used bytes and the limits of the tenant
///
/// Listing, metadata, JSON (text) uploads, moves and deletes go through the
/// REST API (resource "files"). Read downloads, Deploy uploads. Errors as in
/// the REST API, in the caller's language.
module uim.platform.html_repository.presentation.http.controllers.files;

import std.uuid : randomUUID;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.stream.operations : readAllUTF8;
import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

class FilesApiController {
  protected HtmlRepositoryPorts ports;
  protected SecuritySetup security;
  protected string root;
  protected long maxFileBytes;
  protected long maxArchiveBytes;

  this(HtmlRepositoryPorts ports, SecuritySetup security, string apiPath, long maxFileBytes, long maxArchiveBytes = 0) {
    this.ports = ports;
    this.security = security;
    this.root = "/" ~ apiPath.strip("/") ~ "/html-repository";
    this.maxFileBytes = maxFileBytes;
    this.maxArchiveBytes = maxArchiveBytes > 0 ? maxArchiveBytes : maxFileBytes;
  }

  void registerRoutes(URLRouter router) {
    router.post(root ~ "/versions/:id/files", &upload);
    router.post(root ~ "/versions/:id/archive", &archive);
    router.get(root ~ "/files/usage", &usage);
    router.get(root ~ "/files/:id/content", &content);
  }

  void upload(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    handle(req, res, (TenantId t, Caller c) {
      auto u = readUpload(req, cast(size_t) maxFileBytes);
      UploadFileRequest r;
      r.tenantId = t;
      r.caller = c;
      r.versionId = req.params["id"];
      r.path = req.form.get("path", req.query.get("path", u.name));
      if (r.path.strip.length == 0)
        throw HtmlRepositoryException.invalid("error.required", "@field.path");
      r.contentType = req.form.get("contentType", u.contentType);
      r.content = u.content;
      auto f = ports.files.upload(r);
      res.headers["Location"] = root ~ "/files/" ~ f.id.value;
      res.writeJsonBody(fileRow(f), 201);
    });
  }

  void archive(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    handle(req, res, (TenantId t, Caller c) {
      auto u = readUpload(req, cast(size_t) maxArchiveBytes);
      if (!u.present || u.content.length == 0)
        throw HtmlRepositoryException.invalid("error.required", "@field.archive");
      UploadArchiveRequest r;
      r.tenantId = t;
      r.caller = c;
      r.versionId = req.params["id"];
      r.content = u.content;
      r.root = req.form.get("root", req.query.get("root", ""));
      res.writeJsonBody(resultJson(ports.files.uploadArchive(r)), 201);
    });
  }

  void usage(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    handle(req, res, (TenantId t, Caller c) {
      auto u = ports.files.usage(t, c);
      res.writeJsonBody(Json(["files": Json(u.files), "bytes": Json(u.bytes), "maxFileBytes": Json(u.maxFileBytes),
        "maxTenantBytes": Json(u.maxTenantBytes), "percent": Json(u.percent)]), 200);
    });
  }

  void content(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    handle(req, res, (TenantId t, Caller c) {
      auto d = ports.files.download(t, AppFileId(req.params["id"]), c);
      writeDownload(res, d, req.query.get("inline", "") == "true");
    });
  }

  /// Send a stored file: attachment unless inline is asked for and safe.
  static void writeDownload(HTTPServerResponse res, FileDownload d, bool inline) @trusted {
    auto show = inline && isInlineSafe(d.file.contentType);
    res.headers["Content-Disposition"] = contentDisposition(d.file.name, show);
    res.headers["X-Content-Type-Options"] = "nosniff";
    res.headers["Content-Security-Policy"] = "default-src 'none'; img-src 'self'; style-src 'unsafe-inline'; sandbox";
    res.headers["Cache-Control"] = "private, no-store";
    res.headers["ETag"] = d.file.etag;
    res.writeBody(d.content, show ? d.file.contentType : "application/octet-stream");
  }

  protected void handle(HTTPServerRequest req, HTTPServerResponse res,
    scope void delegate(TenantId, Caller) action) @trusted {
    auto requestId = randomUUID.toString;
    auto target = req.requestPath.toString;
    res.headers["Cache-Control"] = "no-store";
    try {
      auto ctx = security.resolve(req, "rest");
      if (security.requireAuthentication && !ctx.authenticated) {
        res.writeJsonBody(HtmlRepositoryApiController.errorBody("401",
            localizedMessage(new Exception("A valid bearer token is required")), requestId, target), 401);
        return;
      }
      action(TenantId(ctx.tenantId), security.callerOf(ctx));
    } catch (HtmlRepositoryException e) {
      auto status = statusOf(e.kind);
      res.writeJsonBody(HtmlRepositoryApiController.errorBody(status.to!string, localizedMessage(e), requestId, target), status);
    } catch (Exception e) {
      logServiceEvent("error", "unhandled file API error", Json([
          "path": Json(target), "error": Json(e.msg), "requestId": Json(requestId)
        ]));
      res.writeJsonBody(HtmlRepositoryApiController.errorBody("500", localizedMessage(new Exception("Internal error")),
          requestId, target), 500);
    }
  }
}
