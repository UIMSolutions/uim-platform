/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Multi tenancy at the HTTP boundary: requests of a suspended tenant are
/// refused (403) before they reach FHIR, REST, OData or /auth — the tenant comes
/// from the verified token (or X-Tenant-Id in open mode). Health, the Fiori
/// app and the login configuration stay reachable.
module uim.platform.health_fhir.infrastructure.security.tenancy;

import vibe.http.server : HTTPServerRequest, HTTPServerResponse, HTTPServerRequestDelegate;
import uim.platform.health_fhir;

mixin(ShowModule!());

@safe:

/// Paths that are not guarded (prefixes); publicPaths names further exact ones.
enum string[] unguardedPaths = ["/health", "/app", "/auth/config", "/auth/login", "/auth/logout", "/favicon"];

bool isGuardedPath(string path, const string[] publicPaths = null) pure {
  if (path == "/" || path.length == 0 || publicPaths.canFind(path))
    return false;
  foreach (p; unguardedPaths)
    if (path.startsWith(p))
      return false;
  return true;
}

/// HTTP middleware: 403 for the requests of suspended tenants.
HTTPServerRequestDelegate withTenantGuard(HTTPServerRequestDelegate handler, SecuritySetup security,
  bool delegate(TenantId) @safe isActive, string[] publicPaths, string fhirRoot) {
  return (HTTPServerRequest req, HTTPServerResponse res) @trusted {
    auto path = req.requestPath.toString;
    if (isGuardedPath(path, publicPaths)) {
      string tenant;
      try
        tenant = security.resolve(req, "guard").tenantId;
      catch (Exception) {
      }
      if (tenant.length && !isActive(TenantId(tenant))) {
        auto message = renderMessage(currentLanguage, "auth.tenantSuspended", [tenant]);
        if (path.startsWith(fhirRoot ~ "/")) {
          res.writeJsonBody(operationOutcome("forbidden", message), 403, fhirContentType);
          return;
        }
        auto e = Json.emptyObject;
        e["code"] = "403";
        e["message"] = message;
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
  auto open = ["/api/v1/health", "/fhir/R4/metadata"];
  assert(isGuardedPath("/api/v1/health-fhir/patients") && isGuardedPath("/odata/v4/health-fhir/Patients"));
  assert(isGuardedPath("/fhir/R4/Patient", open) && !isGuardedPath("/fhir/R4/metadata", open));
  assert(isGuardedPath("/fhir/R4/Patient/metadata", open) && isGuardedPath("/api/v1/health-fhir/patients/health", open));
  assert(isGuardedPath("/auth/me") && !isGuardedPath("/auth/login") && !isGuardedPath("/app/index.html"));
  assert(!isGuardedPath("/health") && !isGuardedPath("/api/v1/health", open) && !isGuardedPath("/"));
}
