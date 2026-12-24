/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// A route of the application router: requests below the source path are
/// answered with the content of an application (its active version), the
/// rest of the path mapped onto the target path inside the application. The
/// longest matching enabled source wins; the priority breaks ties.
module uim.platform.html_repository.domain.entities.app_route;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

struct AppRoute {
  mixin TenantEntity!AppRouteId;

  string name;
  string description;
  string source = "/"; /// path prefix ("/orders")
  HtmlAppId appId;
  string target = "/"; /// path inside the application the source maps to
  RouteAuthentication authenticationType = RouteAuthentication.xsuaa;
  string cacheControl; /// Cache-Control of the answers; "" = the default of the content type
  bool csrfProtection = true;
  int priority; /// higher wins among equally long sources
  bool enabled = true;

  /// Does the route answer the path (exactly the source or below it)?
  bool matches(string path) const {
    if (!enabled)
      return false;
    if (source == "/")
      return path.startsWith("/");
    return path == source || path.startsWith(source ~ "/");
  }

  /// The file path inside the application for a request path ("" = the entry point).
  string targetPathOf(string path) const {
    auto rest = source == "/" ? path : path[min(source.length, path.length) .. $];
    auto t = target == "/" ? "" : target[1 .. $];
    auto r = normalizeFilePath(rest);
    return t.length && r.length ? t ~ "/" ~ r : t.length ? t : r;
  }

  bool isAnonymous() const {
    return authenticationType == RouteAuthentication.none;
  }

  void validate() const {
    requireName(name);
    requireMaxLength(description, maxDescriptionLength, "description");
    requireRoutePath(source, "source");
    requireId(appId.value, "appId");
    requireRoutePath(target, "target");
    requireCacheControl(cacheControl);
    requireRange(priority, 0, 1000, "priority");
  }
}

///
unittest {
  AppRoute r;
  r.name = "orders";
  r.source = "/orders";
  r.appId = HtmlAppId("orders");
  r.validate();
  assert(r.matches("/orders") && r.matches("/orders/index.html") && !r.matches("/ordersX") && !r.matches("/x"));
  assert(r.targetPathOf("/orders/") == "" && r.targetPathOf("/orders/css/a.css") == "css/a.css");
  r.target = "/webapp";
  assert(r.targetPathOf("/orders") == "webapp" && r.targetPathOf("/orders/x.js") == "webapp/x.js");
  r.enabled = false;
  assert(!r.matches("/orders"));
  r.source = "orders";
  assert(failsWith(HtmlRepositoryErrorKind.invalid, () { r.validate(); }));
}
