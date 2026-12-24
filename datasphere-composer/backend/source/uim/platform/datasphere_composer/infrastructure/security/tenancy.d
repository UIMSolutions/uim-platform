/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Multi tenancy at the HTTP boundary: requests of a suspended tenant are
/// refused (403) before they reach REST, OData or /auth — the tenant comes
/// from the verified token (or X-Tenant-Id in open mode). Health, the Fiori
/// app and the login configuration stay reachable.
module uim.platform.datasphere_composer.infrastructure.security.tenancy;

import vibe.http.server : HTTPServerRequest, HTTPServerResponse, HTTPServerRequestDelegate;
import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

/// Paths that are not guarded (prefixes).
/// The web UI (/ui) checks the tenant of its session cookie itself.
enum string[] unguardedPaths = ["/health", "/app", "/ui", "/auth/config", "/auth/login", "/auth/logout", "/favicon"];

bool isGuardedPath(string path) pure {
  if (path == "/" || path.length == 0)
    return false;
  foreach (p; unguardedPaths)
    if (path.startsWith(p))
      return false;
  return !path.endsWith("/health");
}

/// HTTP middleware: 403 for the requests of suspended tenants.
HTTPServerRequestDelegate withTenantGuard(HTTPServerRequestDelegate handler, SecuritySetup security,
  bool delegate(TenantId) @safe isActive) {
  return (HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto path = req.requestPath.toString;
    if (isGuardedPath(path)) {
      string tenant;
      try
        tenant = security.resolve(req, "guard").tenantId;
      catch (Exception) {
      }
      if (tenant.length && !isActive(TenantId(tenant))) {
        auto e = Json.emptyObject;
        e["code"] = "403";
        e["message"] = renderMessage(currentLanguage, "auth.tenantSuspended", [tenant]);
        e["target"] = path;
        res.writeJsonBody(Json(["error": e]), 403);
        return;
      }
    }
    handler(req, res);
  };
}

///
unittest {
  assert(isGuardedPath("/api/v1/datasphere-composer/data-products") && isGuardedPath("/odata/v4/datasphere-composer/Products"));
  assert(isGuardedPath("/auth/me") && !isGuardedPath("/auth/login") && !isGuardedPath("/app/index.html"));
  assert(!isGuardedPath("/health") && !isGuardedPath("/api/v1/health") && !isGuardedPath("/"));
}
