/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Serves the SAP Fiori app (../frontend) under /app for local development.
/// On SAP BTP the approuter serves it instead (frontendDir = "").
module uim.platform.integration_suite.presentation.web.frontend;

import vibe.http.fileserver : serveStaticFiles, HTTPFileServerSettings;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import uim.platform.integration_suite;

mixin(ShowModule!());

@safe:

class FrontendController {
  protected string dir;
  protected bool rootRedirect;

  /// rootRedirect: "/" opens the Fiori app (false when the web console owns "/").
  this(string dir, bool rootRedirect = true) {
    this.dir = dir;
    this.rootRedirect = rootRedirect;
  }

  bool available() const @trusted {
    import std.file : exists, isDir;
    import std.path : buildPath;

    return dir.length > 0 && exists(dir) && isDir(dir) && exists(buildPath(dir, "index.html"));
  }

  void registerRoutes(URLRouter router) @trusted {
    if (!available)
      return;
    auto fs = new HTTPFileServerSettings;
    fs.serverPathPrefix = "/app";
    router.get("/app/*", serveStaticFiles(dir.stripRight("/") ~ "/", fs));
    if (rootRedirect)
      router.get("/", (HTTPServerRequest req, HTTPServerResponse res) { res.redirect("/app/index.html"); });
  }
}
