/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Delivery of static content (the app-runtime of the repository) under
/// <root>/html-repository:
///
///   GET|HEAD /content/{app}/{path…}                      file of the active version of an application
///   GET|HEAD /serve/{path…}                              the content a route answers
///   GET|HEAD /tenants/{tenant}/content/{app}/{path…}     the same for a tenant named in the URL
///   GET|HEAD /tenants/{tenant}/serve/{path…}             (public content of other tenants)
///
/// The tenant comes from the token, X-Tenant-Id (open mode) or the URL; a
/// token of another tenant than the one in the URL counts as anonymous.
/// Private content answers 401 without a token. Answers carry ETag,
/// Cache-Control, X-Content-Type-Options and the version (X-App-Version);
/// If-None-Match → 304.
module uim.platform.html_repository.presentation.http.controllers.content;

import std.uri : decodeComponent;
import std.uuid : randomUUID;
import vibe.http.common : HTTPMethod;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

class ContentController {
  protected HtmlRepositoryPorts ports;
  protected SecuritySetup security;
  protected string root;

  this(HtmlRepositoryPorts ports, SecuritySetup security, string apiPath) {
    this.ports = ports;
    this.security = security;
    this.root = "/" ~ apiPath.strip("/") ~ "/html-repository";
  }

  void registerRoutes(URLRouter router) {
    foreach (method; [HTTPMethod.GET, HTTPMethod.HEAD]) {
      router.match(method, root ~ "/content/*", &byApp);
      router.match(method, root ~ "/serve/*", &byRoute);
      router.match(method, root ~ "/tenants/:tenant/content/*", &byApp);
      router.match(method, root ~ "/tenants/:tenant/serve/*", &byRoute);
    }
  }

  void byApp(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    serve(req, res, "/content/", (ContentRequest r) {
      // "{app}/{path…}"
      auto slash = r.path.indexOf('/');
      auto app = slash >= 0 ? r.path[0 .. slash] : r.path;
      r.path = slash >= 0 ? r.path[slash + 1 .. $] : "";
      if (app.length == 0)
        throw new HtmlRepositoryException(HtmlRepositoryErrorKind.notFound, "rule.contentNotFound", ["/"]);
      return ports.content.byApp(r, app);
    });
  }

  void byRoute(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    serve(req, res, "/serve/", (ContentRequest r) {
      r.path = "/" ~ r.path;
      return ports.content.byRoute(r);
    });
  }

  /// The decoded path after the marker ("/content/" or "/serve/"), keeping a trailing slash.
  static string pathAfter(string requestPath, string marker) @trusted {
    auto at = requestPath.indexOf(marker); // the first: the root of the API comes before it
    auto rest = at >= 0 ? requestPath[at + marker.length .. $] : "";
    string decoded;
    try
      decoded = decodeComponent(rest);
    catch (Exception)
      decoded = rest;
    return decoded;
  }

  protected void serve(HTTPServerRequest req, HTTPServerResponse res, string marker,
    scope ContentResponse delegate(ContentRequest) @safe action) @trusted {
    auto target = req.requestPath.toString;
    try {
      ContentRequest r;
      RequestContext ctx;
      bool valid = true;
      try
        ctx = security.resolve(req, "content");
      catch (Exception) {
        valid = false;
        ctx = RequestContext.local(security.defaultTenant, "content", "anonymous");
      }
      auto urlTenant = req.params.get("tenant", "");
      auto tenant = urlTenant.length ? urlTenant : ctx.tenantId;
      requireId(tenant, "tenant");
      r.tenantId = TenantId(tenant);
      auto sameTenant = urlTenant.length == 0 || urlTenant == ctx.tenantId;
      r.authenticated = valid && sameTenant && (!security.requireAuthentication || ctx.authenticated);
      r.caller = r.authenticated ? security.callerOf(ctx) : Caller.withScopes("anonymous", []);
      r.ifNoneMatch = req.headers.get("If-None-Match", "");
      r.path = pathAfter(target, marker);
      if (!ports.tenants.isActive(r.tenantId))
        throw HtmlRepositoryException.forbidden("auth.tenantSuspended", tenant);

      auto c = action(r);
      res.headers["ETag"] = c.etag;
      res.headers["Cache-Control"] = c.cacheControl;
      res.headers["X-Content-Type-Options"] = "nosniff";
      res.headers["X-App-Version"] = c.versionCode;
      res.headers["X-Cache"] = c.fromCache ? "HIT" : "MISS";
      if (c.status == 304) {
        res.statusCode = 304;
        res.writeVoidBody();
      } else if (req.method == HTTPMethod.HEAD) {
        res.headers["Content-Type"] = c.contentType;
        res.headers["Content-Length"] = c.content.length.to!string;
        res.writeVoidBody();
      } else
        res.writeBody(cast(const(ubyte)[]) c.content, c.contentType);
    } catch (HtmlRepositoryException e) {
      auto status = statusOf(e.kind);
      if (status == 401)
        res.headers["WWW-Authenticate"] = "Bearer";
      res.headers["Cache-Control"] = "no-store";
      res.writeJsonBody(HtmlRepositoryApiController.errorBody(status.to!string, localizedMessage(e),
          randomUUID.toString, target), status);
    } catch (Exception e) {
      auto requestId = randomUUID.toString;
      logServiceEvent("error", "unhandled content error", Json([
          "path": Json(target), "error": Json(e.msg), "requestId": Json(requestId)
        ]));
      res.writeJsonBody(HtmlRepositoryApiController.errorBody("500", localizedMessage(new Exception("Internal error")),
          requestId, target), 500);
    }
  }
}

///
unittest {
  assert(ContentController.pathAfter("/api/v1/html-repository/content/orders/css/a%20b.css", "/content/") == "orders/css/a b.css");
  assert(ContentController.pathAfter("/api/v1/html-repository/serve/orders/", "/serve/") == "orders/");
}
