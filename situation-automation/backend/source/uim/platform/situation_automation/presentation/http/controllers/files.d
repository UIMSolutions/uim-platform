/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// REST API of the file storage under <root>/situation-automation/files:
///
///   GET    /files[?folder=…]          → {count, resources, usage}
///   POST   /files                     multipart/form-data (file, folder?, description?, labels?)
///                                     or the raw body with ?name=…&folder=… → 201
///   GET    /files/{id}                metadata
///   PATCH  /files/{id}                {name?, folder?, description?, labels?}
///   GET    /files/{id}/content        the bytes (attachment; ?inline=true for safe types)
///   DELETE /files/{id}                → 204
///
/// Read lists and downloads, Process uploads and changes the own files, Manage
/// every file. Errors as in the REST API, in the caller's language.
module uim.platform.situation_automation.presentation.http.controllers.files;

import std.uuid : randomUUID;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.stream.operations : readAllUTF8;
import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

class FilesApiController {
  protected SituationAutomationPorts ports;
  protected SecuritySetup security;
  protected string root;
  protected long maxFileBytes;

  this(SituationAutomationPorts ports, SecuritySetup security, string apiPath, long maxFileBytes) {
    this.ports = ports;
    this.security = security;
    this.root = "/" ~ apiPath.strip("/") ~ "/situation-automation/files";
    this.maxFileBytes = maxFileBytes;
  }

  void registerRoutes(URLRouter router) {
    router.get(root, &list);
    router.post(root, &upload);
    router.get(root ~ "/:id", &get);
    router.patch(root ~ "/:id", &update);
    router.get(root ~ "/:id/content", &content);
    router.delete_(root ~ "/:id", &remove);
  }

  void list(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    handle(req, res, (TenantId t, Caller c) {
      auto rows = Json.emptyArray;
      foreach (f; ports.files.list(t, c, req.query.get("folder", "")))
        rows ~= fileJson(f);
      auto u = ports.files.usage(t, c);
      auto j = Json.emptyObject;
      j["count"] = rows.length;
      j["resources"] = rows;
      j["usage"] = Json([
        "files": Json(u.files), "bytes": Json(u.bytes), "maxFileBytes": Json(u.maxFileBytes),
        "maxTenantBytes": Json(u.maxTenantBytes), "folders": texts(u.folders)
      ]);
      res.writeJsonBody(j, 200);
    });
  }

  void upload(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    handle(req, res, (TenantId t, Caller c) {
      auto u = readUpload(req, cast(size_t) maxFileBytes);
      if (!u.present)
        throw SituationAutomationException.invalid("error.required", "@field.file");
      UploadFileRequest r;
      r.tenantId = t;
      r.caller = c;
      r.name = u.name;
      r.contentType = u.contentType;
      r.content = u.content;
      r.folder = req.form.get("folder", req.query.get("folder", ""));
      r.description = req.form.get("description", req.query.get("description", ""));
      r.labels = req.form.get("labels", req.query.get("labels", "")).split(",");
      auto f = ports.files.upload(r);
      res.headers["Location"] = root ~ "/" ~ f.id.value;
      res.writeJsonBody(fileJson(f), 201);
    });
  }

  void get(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    handle(req, res, (TenantId t, Caller c) {
      res.writeJsonBody(fileJson(ports.files.get(t, StoredFileId(req.params["id"]), c)), 200);
    });
  }

  void update(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    handle(req, res, (TenantId t, Caller c) {
      auto body = SituationAutomationApiController.parseBody(req.bodyReader.readAllUTF8(false, 64 * 1024));
      UpdateFileRequest r;
      r.tenantId = t;
      r.caller = c;
      r.id = req.params["id"];
      foreach (k; ["name", "folder", "description"])
        if (k in body) {
          auto v = textOf(body, k);
          if (k == "name")
            r.name = v;
          else if (k == "folder")
            r.folder = v;
          else
            r.description = v;
        }
      if ("labels" in body && body["labels"].type == Json.Type.array) {
        string[] labels;
        foreach (l; body["labels"])
          if (l.type == Json.Type.string)
            labels ~= l.get!string;
        r.labels = labels;
      }
      res.writeJsonBody(fileJson(ports.files.update(r)), 200);
    });
  }

  void content(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    handle(req, res, (TenantId t, Caller c) {
      auto d = ports.files.download(t, StoredFileId(req.params["id"]), c);
      writeDownload(res, d, req.query.get("inline", "") == "true");
    });
  }

  void remove(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    handle(req, res, (TenantId t, Caller c) {
      ports.files.remove(t, StoredFileId(req.params["id"]), c);
      res.statusCode = 204;
      res.writeVoidBody();
    });
  }

  /// Send a stored file: attachment unless inline is asked for and safe.
  static void writeDownload(HTTPServerResponse res, FileDownload d, bool inline) @trusted {
    auto show = inline && isInlineSafe(d.file.contentType);
    res.headers["Content-Disposition"] = contentDisposition(d.file.name, show);
    res.headers["X-Content-Type-Options"] = "nosniff";
    res.headers["Content-Security-Policy"] = "default-src 'none'; img-src 'self'; style-src 'unsafe-inline'; sandbox";
    res.headers["Cache-Control"] = "private, no-store";
    res.headers["ETag"] = "\"" ~ d.file.sha256 ~ "\"";
    res.writeBody(d.content, show ? d.file.contentType : "application/octet-stream");
  }

  static Json fileJson(const StoredFile f) {
    auto j = Json.emptyObject;
    j["id"] = f.id.value;
    j["name"] = f.name;
    j["folder"] = f.folder;
    j["path"] = f.path;
    j["description"] = f.description;
    j["contentType"] = f.contentType;
    j["size"] = f.size;
    j["sha256"] = f.sha256;
    j["labels"] = texts(f.labels);
    j["createdBy"] = f.createdBy.value;
    j["createdAt"] = f.createdAt.toISOExtString;
    j["updatedBy"] = f.updatedBy.value;
    j["updatedAt"] = f.updatedAt.toISOExtString;
    return j;
  }

  protected void handle(HTTPServerRequest req, HTTPServerResponse res,
    scope void delegate(TenantId, Caller) action) @trusted {
    auto requestId = randomUUID.toString;
    auto target = req.requestPath.toString;
    res.headers["Cache-Control"] = "no-store";
    try {
      auto ctx = security.resolve(req, "rest");
      if (security.requireAuthentication && !ctx.authenticated) {
        res.writeJsonBody(SituationAutomationApiController.errorBody("401",
            localizedMessage(new Exception("A valid bearer token is required")), requestId, target), 401);
        return;
      }
      action(TenantId(ctx.tenantId), security.callerOf(ctx));
    } catch (SituationAutomationException e) {
      auto status = statusOf(e.kind);
      res.writeJsonBody(SituationAutomationApiController.errorBody(status.to!string, localizedMessage(e), requestId, target), status);
    } catch (Exception e) {
      logServiceEvent("error", "unhandled file API error", Json([
          "path": Json(target), "error": Json(e.msg), "requestId": Json(requestId)
        ]));
      res.writeJsonBody(SituationAutomationApiController.errorBody("500", localizedMessage(new Exception("Internal error")),
          requestId, target), 500);
    }
  }
}
