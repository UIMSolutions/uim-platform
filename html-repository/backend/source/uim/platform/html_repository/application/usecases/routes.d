/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Routes of the application router (IManageRoutes): unique sources per
/// tenant, the target application must exist; resolution of a request path
/// to the route, application, active version and file that answer it.
module uim.platform.html_repository.application.usecases.routes;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

class ManageRoutesUseCase : ResourceInteractor!(AppRoute, AppRouteId, RouteInput), IManageRoutes {
  this(HtmlRepositoryRepositories repos, IClock clock, IAuditTrail audit, IHtmlRepositoryUnitOfWork unitOfWork,
    HtmlRepositoryPolicy policy) {
    super(repos, clock, audit, unitOfWork, policy);
  }

  protected override IHtmlRepositoryRepository!(AppRoute, AppRouteId) store() {
    return repos.routes;
  }

  protected override string term() {
    return "route";
  }

  protected override string eventPrefix() {
    return "route";
  }

  protected override string writeScope() {
    return manageScope;
  }

  protected override RouteInput toInput(const AppRoute e) {
    return inputOf!RouteInput(e);
  }

  protected override Json auditData(const AppRoute e) {
    return Json(["name": Json(e.name), "source": Json(e.source), "appId": Json(e.appId.value)]);
  }

  protected override void fromInput(TenantId t, ref AppRoute e, RouteInput i, bool creating, const Caller caller) {
    assignInput(e, i);
    e.source = normalizeRoutePath(e.source);
    e.target = normalizeRoutePath(e.target);
    if (e.name.length == 0)
      e.name = e.source;
    appOf(t, e.appId.value); // the target must exist
  }

  protected override void beforeSave(TenantId t, ref AppRoute e, bool creating, const string[] changed, const Caller caller) {
    requireUniqueName(repos.routes.findAll(t), e, "route");
    foreach (o; repos.routes.findAll(t))
      if (o.id != e.id && o.source == e.source && o.priority == e.priority)
        throw HtmlRepositoryException.conflict("rule.routeExists", e.source);
  }

  RouteResolution resolve(TenantId t, string path, const Caller caller) {
    caller.require(readScope);
    RouteResolution r;
    r.path = path.length ? path : "/";
    if (!r.path.startsWith("/"))
      r.path = "/" ~ r.path;
    auto route = resolveRoute(repos.routes.findAll(t), r.path);
    if (route.isNull) {
      r.reason = "rule.contentNotFound";
      return r;
    }
    r.routeId = route.id.value;
    r.routeName = route.name;
    r.authenticationType = cast(string) route.authenticationType;
    auto app = repos.apps.findById(t, route.appId);
    if (app.isNull) {
      r.reason = "rule.contentNotFound";
      return r;
    }
    r.appId = app.id.value;
    r.appName = app.name;
    if (!app.isDeployed) {
      r.reason = "rule.appNotDeployed";
      return r;
    }
    auto host = repos.hosts.findById(t, app.appHostId);
    if (host.isNull || !host.isActive) {
      r.reason = "rule.hostSuspended";
      return r;
    }
    auto ver = repos.versions.findById(t, app.activeVersionId);
    r.versionId = ver.id.value;
    r.versionCode = ver.versionCode;
    r.filePath = contentPathOf(route.targetPathOf(r.path) ~ (r.path.endsWith("/") ? "/" : ""), ver.entryPoint);
    auto file = repos.files.findByPath(t, ver.id, r.filePath);
    // single page applications: paths without an extension answer with the entry point
    if (file.isNull && !baseFileName(r.filePath).canFind('.')) {
      file = repos.files.findByPath(t, ver.id, ver.entryPoint);
      if (!file.isNull)
        r.filePath = ver.entryPoint;
    }
    if (file.isNull) {
      r.reason = "rule.contentNotFound";
      return r;
    }
    r.fileId = file.id.value;
    r.found = true;
    return r;
  }
}
