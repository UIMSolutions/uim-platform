/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Delivery of static content (IDeliverContent): the files of the active
/// version of an application, by application name or through a route.
/// Private applications need a token with Read (routes with
/// authenticationType "none" and public applications are anonymous).
/// Answers carry the ETag of the file (304 for a matching If-None-Match) and a
/// Cache-Control (of the route, else by content type). Unknown paths without a
/// file extension fall back to the entry point (client-side routing of single
/// page applications). Served files are kept in the content cache.
module uim.platform.html_repository.application.usecases.content;

import std.exception : assumeUnique;
import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

class ContentDeliveryUseCase : HtmlRepositoryInteractor, IDeliverContent {
  protected IFileContentStore contents;
  protected IContentCache cache;

  this(HtmlRepositoryRepositories repos, IClock clock, IAuditTrail audit, IHtmlRepositoryUnitOfWork unitOfWork,
    HtmlRepositoryPolicy policy, IFileContentStore contents, IContentCache cache = null) {
    super(repos, clock, audit, unitOfWork, policy);
    enforce(contents !is null, "ContentDeliveryUseCase needs a file content store");
    this.contents = contents;
    this.cache = cache !is null ? cache : new NullContentCache;
  }

  ContentResponse byApp(ContentRequest r, string appName) {
    auto app = repos.apps.findByName(r.tenantId, appName);
    if (app.isNull)
      throw notFound("/" ~ appName ~ "/" ~ r.path);
    if (!app.isPublic)
      requireReader(r, app.name);
    return deliver(r, app, r.path, "");
  }

  ContentResponse byRoute(ContentRequest r) {
    auto path = r.path.length && r.path[0] == '/' ? r.path : "/" ~ r.path;
    auto route = resolveRoute(repos.routes.findAll(r.tenantId), path);
    if (route.isNull)
      throw notFound(path);
    auto app = repos.apps.findById(r.tenantId, route.appId);
    if (app.isNull)
      throw notFound(path);
    if (!route.isAnonymous && !app.isPublic)
      requireReader(r, app.name);
    return deliver(r, app, route.targetPathOf(path) ~ (path.length > 1 && path.endsWith("/") ? "/" : ""),
      route.cacheControl);
  }

  ContentCacheStats cacheStats(TenantId t, const Caller caller) {
    caller.require(readScope);
    return cache.stats(t);
  }

  PurgeResult purgeCache(TenantId t, const Caller caller) {
    caller.require(manageScope);
    auto n = cache.purgeTenant(t);
    emit("cache.purged", t, caller.user, t.value, Json(["entries": Json(n)]));
    return PurgeResult(n);
  }

  // ── helpers ───────────────────────────────────────────────────────────────

  protected static HtmlRepositoryException notFound(string path) {
    return new HtmlRepositoryException(HtmlRepositoryErrorKind.notFound, "rule.contentNotFound", [path]);
  }

  /// Private content: a valid token (else 401) with the Read scope (else 403).
  protected static void requireReader(const ContentRequest r, string appName) {
    if (!r.authenticated)
      throw HtmlRepositoryException.unauthorized("rule.contentPrivate", appName);
    r.caller.require(readScope);
  }

  protected ContentResponse deliver(const ContentRequest r, const HtmlApp app, string requested, string cacheControl) {
    auto t = r.tenantId;
    if (!app.isDeployed)
      throw notFound("/" ~ app.name ~ "/" ~ requested);
    auto host = repos.hosts.findById(t, app.appHostId);
    if (host.isNull || !host.isActive)
      throw new HtmlRepositoryException(HtmlRepositoryErrorKind.notFound, "rule.hostSuspended", [host.name]);
    auto ver = repos.versions.findById(t, app.activeVersionId);
    if (ver.isNull)
      throw notFound("/" ~ app.name ~ "/" ~ requested);

    auto path = contentPathOf(requested, ver.entryPoint);
    auto cached = cache.get(t, ver.id, path);
    auto fromCache = !cached.isNull;
    if (!fromCache) {
      auto file = repos.files.findByPath(t, ver.id, path);
      // single page applications: unknown paths without an extension → the entry point
      if (file.isNull && !baseFileName(path).canFind('.'))
        file = repos.files.findByPath(t, ver.id, ver.entryPoint);
      if (file.isNull)
        throw notFound("/" ~ app.name ~ "/" ~ path);
      auto data = contents.read(t, file.id.value);
      if (data is null && file.size > 0)
        throw notFound("/" ~ app.name ~ "/" ~ path);
      cached = CachedContent(file.id, file.path, file.contentType, file.etag, () @trusted {
        return assumeUnique(data);
      }());
      cache.put(t, ver.id, cached);
    }

    ContentResponse res;
    res.contentType = cached.contentType;
    res.etag = cached.etag;
    res.cacheControl = cacheControl.length ? cacheControl : defaultCacheControl(cached.path, cached.contentType,
      ver.entryPoint);
    res.appName = app.name;
    res.versionCode = ver.versionCode;
    res.path = cached.path;
    res.fromCache = fromCache;
    if (etagMatches(r.ifNoneMatch, cached.etag))
      res.status = 304;
    else
      res.content = cached.content;
    return res;
  }
}

/// Does an If-None-Match header match the ETag ("*", lists, weak validators)?
bool etagMatches(string header, string etag) pure {
  if (header.strip.length == 0 || etag.length == 0)
    return false;
  foreach (part; header.split(",")) {
    auto p = part.strip;
    if (p.startsWith("W/"))
      p = p[2 .. $];
    if (p == "*" || p == etag)
      return true;
  }
  return false;
}

///
unittest {
  assert(etagMatches("\"a\"", "\"a\"") && etagMatches("W/\"a\", \"b\"", "\"a\"") && etagMatches("*", "\"x\""));
  assert(!etagMatches("", "\"a\"") && !etagMatches("\"b\"", "\"a\""));
}
