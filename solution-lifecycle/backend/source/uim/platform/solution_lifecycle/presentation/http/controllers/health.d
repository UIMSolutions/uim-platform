/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Liveness/readiness: GET /health and <apiPath>/health (Kubernetes / CF probes).
module uim.platform.solution_lifecycle.presentation.http.controllers.health;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

class SolutionLifecycleHealthController {
  protected Json info;
  protected HousekeepingMetrics metrics;

  this(const SolutionLifecycleConfig config, string storageLocation, string securityMode, HousekeepingMetrics metrics = null) {
    this.metrics = metrics;
    info = Json.emptyObject;
    info["status"] = "UP";
    info["service"] = config.serviceName;
    info["version"] = config.serviceVersion;
    info["storage"] = config.storage.kind;
    info["security"] = securityMode;
    info["api"] = config.apiPath ~ "/" ~ restRoot;
    info["odata"] = config.odataPath;
    info["languages"] = texts(supportedLanguages);
    info["housekeeping"] = config.housekeepingIntervalSeconds > 0
      ? "every " ~ config.housekeepingIntervalSeconds.to!string ~ "s" : "on demand";
    info["operations"] = config.operationIntervalSeconds > 0
      ? "every " ~ config.operationIntervalSeconds.to!string ~ "s" : "by polling";
  }

  void registerRoutes(URLRouter router, string apiPath) {
    router.get("/health", &handle);
    router.get("/" ~ apiPath.strip("/") ~ "/health", &handle);
  }

  void handle(HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto j = info.clone;
    if (metrics !is null) {
      auto w = metrics.toJson();
      w["schedule"] = info["housekeeping"];
      j["housekeeping"] = w;
    }
    res.headers["Cache-Control"] = "no-store";
    res.writeJsonBody(j);
  }
}
