/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Guard of the HTTP boundary: requests of a suspended tenant (403) and of
/// deleted or locked accounts (401) are refused before they reach REST,
/// OData or /auth, although their token is still valid. Tenant and user come
/// from the verified token (X-Tenant-Id only in open mode). Health, the Fiori
/// app and the login stay reachable.
module uim.platform.service_manager.infrastructure.security.tenancy;

import vibe.http.server : HTTPServerRequest, HTTPServerResponse, HTTPServerRequestDelegate;
import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

/// Paths that are not guarded (prefixes).
enum string[] unguardedPaths = ["/health", "/app/", "/auth/config", "/auth/login", "/auth/logout", "/favicon"];

bool isGuardedPath(string path) pure {
  return path.length > 0 && path != "/" && !path.endsWith("/health") && !unguardedPaths.any!(p => path.startsWith(p));
}

HTTPServerRequestDelegate withAccessGuard(HTTPServerRequestDelegate handler, SecuritySetup security, ServiceManagerPorts ports) {
  return (HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto path = req.requestPath.toString;
    if (isGuardedPath(path)) {
      auto ctx = security.resolve(req, "guard");
      auto tenant = TenantId(ctx.tenantId);
      if (!ports.tenants.isActive(tenant)) {
        refuse(res, 403, renderMessage(currentLanguage, "auth.tenantSuspended", [tenant.value]), path);
        return;
      }
      if (security.loginEnabled && ctx.authenticated && !ports.users.hasAccess(tenant, UserAccountId(ctx.userId))) {
        refuse(res, 401, renderMessage(currentLanguage, "auth.tokenRequired", null), path);
        return;
      }
    }
    handler(req, res);
  };
}

private void refuse(HTTPServerResponse res, int status, string message, string target) @trusted {
  res.headers["Cache-Control"] = "no-store";
  res.writeJsonBody(Json(["error": Json([
      "code": Json(status.to!string), "message": Json(message), "target": Json(target)
    ])]), status);
}

///
unittest {
  assert(isGuardedPath("/api/v1/service-manager/service-instances") && isGuardedPath("/odata/v4/service-manager/ServiceInstances"));
  assert(isGuardedPath("/auth/me") && !isGuardedPath("/auth/login") && !isGuardedPath("/app/index.html"));
  assert(!isGuardedPath("/health") && !isGuardedPath("/api/v1/health") && !isGuardedPath("/"));
}
