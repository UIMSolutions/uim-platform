/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// HTTP server entry point (composition root):
///   REST    /api/v1/html-repository/...          (app hosts, applications, versions, files, routes,
///                                                deployments, tenants, notifications, search,
///                                                statistics, users, roles, logs)
///   Upload  /api/v1/html-repository/versions/{id}/files | /archive (single files, ZIP archives)
///   Content /api/v1/html-repository/content/{app}/… and /serve/… (ETag, Cache-Control, cache)
///   OData   /odata/v4/html-repository            ($metadata, $batch — SAP Fiori)
///   Web     /ui                                  (tabler.io + htmx: dashboard, hosts, applications,
///                                                file storage, routes, users, roles & rights;
///                                                English and German)
///   Fiori   /app/index.html                      (local development; approuter on BTP)
///   Auth    /auth/config, /auth/login, /auth/me, /auth/password, /auth/logout (built-in JWT login)
///   Health  /health, /api/v1/health
/// Every request runs in the language of its Accept-Language header (en, de);
/// requests of suspended tenants are refused with 403 (multi tenancy).
module app;

import vibe.core.core : runApplication;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerSettings, listenHTTP;
import uim.platform.html_repository;

@safe:

version (unittest) {
} else {
  int main() {
    auto config = loadHtmlRepositoryConfig();
    auto container = new HtmlRepositoryContainer(config);
    auto security = container.security;
    container.engine.enforceScopes = security.requireAuthentication;
    foreach (tenant; tenantsToBootstrap(config))
      container.bootstrapTenant(tenant);
    if (security.mode == "jwt")
      bootstrapLogin(container);

    auto router = new URLRouter;
    new HtmlRepositoryHealthController(config, container.storage.location, security.mode, container.metrics)
      .registerRoutes(router, config.apiPath);
    new AuthController(container.ports, security, config.defaultLanguage).registerRoutes(router);
    // before the REST API: /files/usage is no file id
    new FilesApiController(container.ports, security, config.apiPath, config.policy.maxFileBytes,
      config.policy.maxArchiveBytes).registerRoutes(router);
    new ContentController(container.ports, security, config.apiPath).registerRoutes(router);
    new HtmlRepositoryApiController(container.engine, container.ports, security, config.apiPath, config.serviceVersion,
      config.maxRequestBytes, capabilitiesJson(config.storage.kind, security.mode, config.policy)).registerRoutes(router);

    auto odata = new ODataController(container.engine, config.odataPath, config.defaultTenant);
    odata.verifier = security.verifier;
    odata.requireAuthentication = security.requireAuthentication;
    odata.maxBodySize = config.maxRequestBytes;
    odata.registerRoutes(router);

    auto frontend = new FrontendController(config.frontendDir, config.webPath);
    if (config.webPath.length) {
      WebOptions web;
      web.base = config.webPath;
      web.secureCookies = config.secureCookies;
      web.sessionSeconds = config.tokenTtlSeconds;
      web.maxFileBytes = config.policy.maxFileBytes;
      web.maxArchiveBytes = config.policy.maxArchiveBytes;
      web.apiRoot = "/" ~ config.apiPath.strip("/");
      web.fioriAvailable = frontend.available;
      new WebController(container.ports, security, web).registerRoutes(router);
    }
    frontend.registerRoutes(router);

    auto worker = new HousekeepingWorker(container.ports, config.workerTenants, container.metrics);
    worker.start(config.housekeepingIntervalSeconds);

    auto settings = new HTTPServerSettings;
    settings.port = config.port;
    settings.bindAddresses = [config.host];
    if (config.tlsEnabled) {
      import vibe.stream.tls : createTLSContext, TLSContextKind;

      auto tls = createTLSContext(TLSContextKind.server);
      tls.useCertificateChainFile(config.tlsCertificateFile);
      tls.usePrivateKeyFile(config.tlsKeyFile);
      settings.tlsContext = tls;
    }
    // uploads may be larger than JSON requests (multipart overhead included)
    settings.maxRequestSize = max(config.maxRequestBytes, cast(size_t) max(config.policy.maxFileBytes,
      config.policy.maxArchiveBytes) + 64 * 1024);
    auto ports = container.ports;
    auto guarded = withTenantGuard(&router.handleRequest, security, (TenantId t) => ports.tenants.isActive(t));
    auto listener = listenHTTP(settings, withRequestLogging(withLanguage(guarded, config.defaultLanguage),
      config.serviceName));
    scope (exit)
      listener.stopListening();

    container.audit.record("service.started", TenantId(config.defaultTenant), UserId(systemActor), config.serviceName,
      Json(["version": Json(config.serviceVersion), "security": Json(security.mode), "storage": Json(config.storage.kind)]));
    logServiceEvent("info", "listening", Json([
        "host": Json(config.host), "port": Json(config.port), "https": Json(config.tlsEnabled), "storage": Json(config.storage.kind),
        "location": Json(maskUriCredentials(container.storage.location)), "security": Json(security.mode),
        "api": Json(config.apiPath ~ "/html-repository"), "odata": Json(config.odataPath),
        "fiori": Json(frontend.available ? "/app/index.html" : ""),
        "web": Json(config.webPath), "files": Json(container.fileContents.location),
        "language": Json(config.defaultLanguage),
        "sources": Json(config.sources.map!(s => Json(s)).array)
      ]));
    return runApplication();
  }

  /// The default tenant and the worker tenants get the built-in roles.
  string[] tenantsToBootstrap(const HtmlRepositoryConfig config) {
    string[] tenants = [config.defaultTenant];
    foreach (t; config.workerTenants)
      if (!tenants.canFind(t))
        tenants ~= t;
    return tenants;
  }

  /// jwt mode: warn about a generated secret, create the first administrator.
  void bootstrapLogin(HtmlRepositoryContainer container) {
    auto config = container.config;
    if (container.security.generatedSecret)
      logServiceEvent("warning", "no jwtSecret configured: using a random secret, tokens end with this process",
        Json(["hint": Json("set HTML_REPOSITORY_JWT_SECRET (>= 32 characters)")]));
    auto password = config.adminPassword;
    auto generated = password.length == 0;
    if (generated)
      password = randomToken(12);
    if (container.ports.users.ensureAdministrator(TenantId(config.defaultTenant), config.adminUser, password))
      logServiceEvent("warning", "created the administrator of the built-in login", Json([
          "tenant": Json(config.defaultTenant), "user": Json(config.adminUser),
          "password": Json(generated ? password : "(from adminPassword)"),
          "hint": Json("change it: POST /auth/password or uim-html-repository-cli passwd")
        ]));
  }
}
