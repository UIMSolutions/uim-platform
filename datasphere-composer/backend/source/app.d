/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// HTTP server entry point (composition root):
///   REST    /api/v1/datasphere-composer/...  (providers, data products, rules, source configurations,
///                                           mappings, records, runs, profiles, tenants, notifications,
///                                           search, statistics, users, roles, rights, files, logs)
///   OData   /odata/v4/datasphere-composer            ($metadata, $batch — SAP Fiori)
///   Web UI  /ui                             (tabler.io + htmx: overview, file storage, users, roles & rights)
///   Fiori   /app/index.html                 (local development; approuter on BTP)
///   Auth    /auth/config, /auth/login, /auth/me, /auth/password, /auth/logout (built-in JWT login)
///   Health  /health, /api/v1/health
/// Every request runs in the language of its Accept-Language header (en, de);
/// requests of suspended tenants are refused with 403 (multi tenancy).
module app;

import vibe.core.core : runApplication;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, HTTPServerSettings, listenHTTP;
import uim.platform.datasphere_composer;

@safe:

version (unittest) {
} else {
  int main() {
    auto config = loadComposerConfig();
    auto container = new ComposerContainer(config);
    auto security = container.security;
    container.engine.enforceScopes = security.requireAuthentication;
    foreach (tenant; tenantsToBootstrap(config))
      container.bootstrapTenant(tenant);
    if (security.mode == "jwt")
      bootstrapLogin(container);

    auto router = new URLRouter;
    new ComposerHealthController(config, container.storage.location, security.mode, container.metrics)
      .registerRoutes(router, config.apiPath);
    new AuthController(container.ports, security, config.defaultLanguage).registerRoutes(router);
    auto api = new ComposerApiController(container.engine, container.ports, security, config.apiPath, config.serviceVersion,
      config.maxRequestBytes, capabilitiesJson(config.storage.kind, security.mode, config.policy));
    api.maxFileBytes = config.policy.maxFileBytes;
    api.registerRoutes(router);

    auto odata = new ODataController(container.engine, config.odataPath, config.defaultTenant);
    odata.verifier = security.verifier;
    odata.requireAuthentication = security.requireAuthentication;
    odata.maxBodySize = config.maxRequestBytes;
    odata.registerRoutes(router);

    auto frontend = new FrontendController(config.frontendDir);
    frontend.redirectRoot = !config.webEnabled;
    frontend.registerRoutes(router);

    if (config.webEnabled) {
      WebOptions web;
      web.defaultLanguage = config.defaultLanguage;
      web.apiRoot = config.apiPath ~ "/datasphere-composer";
      web.tokenTtlSeconds = config.tokenTtlSeconds;
      web.fiori = frontend.available;
      web.serviceVersion = config.serviceVersion;
      web.minPasswordLength = config.policy.minPasswordLength;
      new WebController(container.ports, security, web).registerRoutes(router);
      router.get("/", (HTTPServerRequest req, HTTPServerResponse res) { res.redirect("/ui"); });
    }

    auto worker = new HousekeepingWorker(container.ports, config.workerTenants, container.metrics);
    worker.start(config.housekeepingIntervalSeconds);

    auto settings = new HTTPServerSettings;
    settings.port = config.port;
    settings.bindAddresses = [config.host];
    // uploads of the file storage may be larger than JSON bodies
    settings.maxRequestSize = max(config.maxRequestBytes, cast(ulong) config.policy.maxFileBytes + 64 * 1024);
    auto ports = container.ports;
    auto guarded = withTenantGuard(&router.handleRequest, security, (TenantId t) => ports.tenants.isActive(t));
    auto listener = listenHTTP(settings, withRequestLogging(withLanguage(guarded, config.defaultLanguage),
      config.serviceName));
    scope (exit)
      listener.stopListening();

    container.audit.record("service.started", TenantId(config.defaultTenant), UserId(systemActor), config.serviceName,
      Json(["version": Json(config.serviceVersion), "security": Json(security.mode), "storage": Json(config.storage.kind)]));
    logServiceEvent("info", "listening", Json([
        "host": Json(config.host), "port": Json(config.port), "storage": Json(config.storage.kind),
        "location": Json(maskUriCredentials(container.storage.location)), "security": Json(security.mode),
        "api": Json(config.apiPath ~ "/datasphere-composer"), "odata": Json(config.odataPath),
        "fiori": Json(frontend.available ? "/app/index.html" : ""), "web": Json(config.webEnabled ? "/ui" : ""),
        "files": Json(container.fileContents.kind ~ (container.fileContents.location.length ? " " ~ container.fileContents.location : "")),
        "secretKey": Json(container.secretKey.source), "language": Json(config.defaultLanguage),
        "sources": Json(config.sources.map!(s => Json(s)).array)
      ]));
    return runApplication();
  }

  /// The default tenant and the worker tenants get the built-in roles.
  string[] tenantsToBootstrap(const ComposerConfig config) {
    string[] tenants = [config.defaultTenant];
    foreach (t; config.workerTenants)
      if (!tenants.canFind(t))
        tenants ~= t;
    return tenants;
  }

  /// jwt mode: warn about a generated secret, create the first administrator.
  void bootstrapLogin(ComposerContainer container) {
    auto config = container.config;
    if (container.security.generatedSecret)
      logServiceEvent("warning", "no jwtSecret configured: using a random secret, tokens end with this process",
        Json(["hint": Json("set DATASPHERE_COMPOSER_JWT_SECRET (>= 32 characters)")]));
    auto password = config.adminPassword;
    auto generated = password.length == 0;
    if (generated)
      password = randomToken(12);
    if (container.ports.users.ensureAdministrator(TenantId(config.defaultTenant), config.adminUser, password))
      logServiceEvent("warning", "created the administrator of the built-in login", Json([
          "tenant": Json(config.defaultTenant), "user": Json(config.adminUser),
          "password": Json(generated ? password : "(from adminPassword)"),
          "hint": Json("change it: POST /auth/password or uim-datasphere-composer-cli passwd")
        ]));
  }
}
