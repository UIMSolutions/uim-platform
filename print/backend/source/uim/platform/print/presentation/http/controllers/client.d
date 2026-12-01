/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// HTTP adapter of the print client protocol under <root>/print/client
/// (default /api/v1/print/client). Clients authenticate with their client
/// token — "Authorization: PrintClient <token>" or "X-Print-Client-Token:
/// <token>" — not with a user login; the tenant comes from X-Tenant-Id
/// (default: the default tenant).
///
///   POST /heartbeat                {clientVersion?, hostName?, ipAddress?, osType?, osVersion?, status?, message?}
///   GET  /tasks?max=<n>            fetch pending tasks of the client's printers (they become "fetched")
///   GET  /documents/{id}           the document of a fetched task (binary)
///   POST /tasks/{id}/status        {status: processing|printed|failed|pending, errorMessage?}
module uim.platform.print.presentation.http.controllers.client;

import std.uuid : randomUUID;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import vibe.stream.operations : readAllUTF8;
import uim.platform.print;

mixin(ShowModule!());

@safe:

class PrintClientController {
  protected PrtPorts ports;
  protected string root;
  protected string defaultTenant;

  this(PrtPorts ports, string apiPath = "/api/v1", string defaultTenant = "default") {
    this.ports = ports;
    this.root = "/" ~ apiPath.strip("/") ~ "/print/client";
    this.defaultTenant = defaultTenant;
  }

  void registerRoutes(URLRouter router) {
    router.post(root ~ "/heartbeat", &heartbeat);
    router.get(root ~ "/tasks", &fetch);
    router.post(root ~ "/tasks/:id/status", &report);
    router.get(root ~ "/documents/:id", &download);
  }

  /// The token of a request ("" if none).
  static string tokenOf(HTTPServerRequest req) @trusted {
    auto auth = req.headers.get("Authorization", "").strip;
    if (auth.startsWith("PrintClient "))
      return auth["PrintClient ".length .. $].strip;
    return req.headers.get("X-Print-Client-Token", "").strip;
  }

  protected TenantId tenantOfRequest(HTTPServerRequest req) @trusted {
    auto t = req.headers.get("X-Tenant-Id", "").strip;
    return TenantId(t.length && isValidId(t) ? t : defaultTenant);
  }

  void heartbeat(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    serve(req, res, (TenantId t, PrintClient c) {
      auto body = PrtApiController.parseBody(req.bodyReader.readAllUTF8(false, 64 * 1024));
      HeartbeatInput i;
      i.clientVersion = textOf(body, "clientVersion");
      i.hostName = textOf(body, "hostName");
      i.ipAddress = textOf(body, "ipAddress");
      if (i.ipAddress.length == 0)
        i.ipAddress = req.clientAddress.toAddressString;
      i.osType = textOf(body, "osType");
      i.osVersion = textOf(body, "osVersion");
      i.status = textOf(body, "status");
      i.message = textOf(body, "message");
      return clientInfoJson(ports.clientProtocol.heartbeat(t, c, i));
    });
  }

  void fetch(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    serve(req, res, (TenantId t, PrintClient c) {
      size_t max;
      try
        max = req.query.get("max", "0").to!size_t;
      catch (Exception) {
      }
      auto jobs = ports.clientProtocol.fetch(t, c, max);
      auto items = Json.emptyArray;
      foreach (job; jobs)
        items ~= clientJobJson(job, root ~ "/documents/" ~ job.document.id.value);
      return Json(["count": Json(jobs.length), "tasks": items, "client": clientInfoJson(c)]);
    });
  }

  void report(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    serve(req, res, (TenantId t, PrintClient c) {
      auto body = PrtApiController.parseBody(req.bodyReader.readAllUTF8(false, 64 * 1024));
      auto x = ports.clientProtocol.report(t, c, PrintTaskId(req.params.get("id", "")), textOf(body, "status"),
        textOf(body, "errorMessage"));
      return Json(["id": Json(x.id.value), "status": Json(cast(string) x.status), "retryCount": Json(x.retryCount)]);
    });
  }

  void download(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    try {
      auto t = tenantOfRequest(req);
      auto c = ports.clientProtocol.authenticate(t, tokenOf(req));
      auto content = ports.clientProtocol.download(t, c, PrintDocumentId(req.params.get("id", "")));
      if (content.bytes.length == 0 && content.storageUri.length) {
        res.redirect(content.storageUri, 303);
        return;
      }
      res.headers["Cache-Control"] = "no-store";
      res.headers["Content-Disposition"] = "attachment; filename=\"" ~ content.fileName.replace("\"", "") ~ "\"";
      res.writeBody(content.bytes, content.mimeType);
    } catch (Exception e) {
      fail(req, res, e);
    }
  }

  protected void serve(HTTPServerRequest req, HTTPServerResponse res,
    scope Json delegate(TenantId, PrintClient) @safe action) @trusted {
    try {
      auto t = tenantOfRequest(req);
      auto c = ports.clientProtocol.authenticate(t, tokenOf(req));
      auto body = action(t, c);
      res.headers["Cache-Control"] = "no-store";
      res.writeJsonBody(body, 200);
    } catch (Exception e) {
      fail(req, res, e);
    }
  }

  protected void fail(HTTPServerRequest req, HTTPServerResponse res, Exception e) @trusted {
    auto requestId = randomUUID.toString;
    int status = 500;
    string message;
    if (auto p = cast(PrintException) e) {
      status = statusOf(p.kind);
      message = localizedMessage(p);
    } else if (auto s = cast(EntitySetException) e) {
      status = s.status;
      message = localizedMessage(s);
    } else {
      message = localizedMessage(new Exception("Internal error"));
      logServiceEvent("error", "print client request failed", Json([
          "path": Json(req.requestPath.toString), "error": Json(e.msg), "requestId": Json(requestId)
        ]));
    }
    if (status == 401)
      res.headers["WWW-Authenticate"] = "PrintClient";
    res.headers["Cache-Control"] = "no-store";
    res.writeJsonBody(PrtApiController.errorBody(status.to!string, message, requestId, req.requestPath.toString), status);
  }
}
