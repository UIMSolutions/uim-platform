/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// GET <root>/monitoring: request metrics and the recent log. The log spans
/// all tenants, so only administrators of the provider tenant see it.
module uim.platform.service_manager.presentation.http.controllers.monitoring;

import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse;
import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

class MonitoringController {
  protected RequestMetrics metrics;
  protected RecentLog log;
  protected SecuritySetup security;
  protected string path;

  this(RequestMetrics metrics, RecentLog log, SecuritySetup security, string restPath) {
    this.metrics = metrics;
    this.log = log;
    this.security = security;
    this.path = "/" ~ restPath.strip("/") ~ "/monitoring";
  }

  void registerRoutes(URLRouter router) {
    router.get(path, &show);
  }

  void show(HTTPServerRequest req, HTTPServerResponse res) {
    auto ctx = security.resolve(req, "rest");
    if (security.requireAuthentication && !ctx.authenticated)
      return writeErrorBody(res, 401, "Unauthorized", localizedMessage(new Exception("A valid bearer token is required")));
    if (!security.permits(ctx, adminScope))
      return writeErrorBody(res, 403, "Forbidden", localizedMessage(ServiceManagerException.forbidden("error.missingScope", adminScope)));
    if (ctx.tenantId != security.defaultTenant)
      return writeErrorBody(res, 403, "Forbidden", localizedMessage(ServiceManagerException.forbidden("rule.providerOnly",
          security.defaultTenant)));
    auto body = metrics.toJson;
    body["log"] = log.recent.map!(e => Json(["at": Json(isoTimeText(e.at)), "level": Json(e.level), "text": Json(e.text)])).array;
    res.headers["Cache-Control"] = "no-store";
    res.writeJsonBody(body);
  }
}
