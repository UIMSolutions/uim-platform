/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Serves the SAP Fiori app (../frontend) under /app for local development.
/// On SAP BTP the approuter serves it instead (frontendDir = ""). "/" leads
/// to the tabler.io web interface if it is on, else to the Fiori app.
module uim.platform.situation_automation.presentation.web.frontend;

import vibe.http.fileserver : serveStaticFiles, HTTPFileServerSettings;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

class FrontendController {
  protected string dir;
  protected string home; /// target of "/" ("" = the Fiori app)

  this(string dir, string home = "") {
    this.dir = dir;
    this.home = home;
  }

  bool available() const @trusted {
    import std.file : exists, isDir;
    import std.path : buildPath;

    return dir.length > 0 && exists(dir) && isDir(dir) && exists(buildPath(dir, "index.html"));
  }

  void registerRoutes(URLRouter router) @trusted {
    auto target = home.length ? home : available ? "/app/index.html" : "";
    if (target.length)
      router.get("/", (HTTPServerRequest req, HTTPServerResponse res) { res.redirect(target); });
    if (!available)
      return;
    auto fs = new HTTPFileServerSettings;
    fs.serverPathPrefix = "/app";
    router.get("/app/*", serveStaticFiles(dir.stripRight("/") ~ "/", fs));
  }
}
