/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// HTTP server entry point (composition root):
///   Console /ui                        (tabler.io, htmx; "/" redirects to it)
///   REST    /api/v1/service-manager/... (also files/:id/content and monitoring)
///   OData   /odata/v4/service-manager  ($metadata, $batch — SAP Fiori)
///   Fiori   /app/index.html            (local development; approuter on BTP)
///   Auth    /auth/config, /auth/login, /auth/me, /auth/password, /auth/logout (built-in login)
///   Health  /health
/// Answers are in the language of Accept-Language (en, de, fr, es, ja, tr). Requests of
/// suspended tenants and locked or deleted users are refused.
module app;

import vibe.core.core : runApplication;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, HTTPServerSettings, listenHTTP;
import vibe.stream.tls : createTLSContext, TLSContextKind;
import uim.platform.service_manager;

@safe:

version (unittest) {
} else {
  int main() {
    auto config = loadServiceManagerConfig();
    auto container = new ServiceManagerContainer(config);
    auto security = container.security;
    container.engine.enforceScopes = security.requireAuthentication;
    bootstrap(container);

    // attached after the bootstrap: the monitoring page must not show the initial password
    auto recentLog = RecentLog.attach();
    auto metrics = new RequestMetrics([["console", config.consolePath], ["rest", config.restPath], ["odata", config.odataPath],
        ["login", "/auth"], ["health", "/health"]]);

    auto router = new URLRouter;
    new ServiceManagerHealthController(config, security.mode).registerRoutes(router, config.restPath);
    new AuthController(container.ports, security, config.defaultLanguage).registerRoutes(router);
    new FileController(container.engine, container.ports.files, security, config.restPath).registerRoutes(router);
    new MonitoringController(metrics, recentLog, security, config.restPath).registerRoutes(router);
    new ServiceManagerRestController(container.engine, container.ports, security, config.restPath, config.maxRequestBytes)
      .registerRoutes(router);

    auto odata = new ODataController(container.engine, config.odataPath, config.defaultTenant);
    odata.verifier = security.verifier;
    odata.requireAuthentication = security.requireAuthentication;
    odata.maxBodySize = config.maxRequestBytes;
    odata.registerRoutes(router);

    auto frontend = new FrontendController(config.frontendDir);
    if (config.consolePath.length) {
      // on SAP BTP the approuter serves the Fiori app
      auto fioriUrl = config.authMode == "xsuaa" ? "/index.html" : frontend.available ? "/app/index.html" : "";
      new WebConsoleController(container.engine, container.ports, config, security, metrics, recentLog, fioriUrl)
        .registerRoutes(router);
      // before the frontend, which would redirect to the Fiori app
      router.get("/", (HTTPServerRequest req, HTTPServerResponse res) { res.redirect(config.consolePath); });
    }
    frontend.registerRoutes(router);

    new CatalogSyncWorker(container.ports.catalogSync, &container.workerTenants).start(config.catalogSyncMinutes);
    new LogRetentionWorker(container.ports.auditLog, &container.workerTenants).start();

    auto settings = new HTTPServerSettings;
    settings.port = config.port;
    settings.bindAddresses = [config.host];
    settings.maxRequestSize = max(config.maxRequestBytes, config.maxUploadBytes); // withBodyLimit keeps the others small
    if (config.usesTls) {
      settings.tlsContext = createTLSContext(TLSContextKind.server);
      settings.tlsContext.useCertificateChainFile(config.tlsCertFile);
      settings.tlsContext.usePrivateKeyFile(config.tlsKeyFile);
    }
    auto guarded = withBodyLimit(withAccessGuard(&router.handleRequest, security, container.ports), (string path) {
      return path == config.restPath ~ "/files" || (config.consolePath.length && path == config.consolePath ~ "/files")
        ? config.maxUploadBytes : config.maxRequestBytes;
    });
    auto listener = listenHTTP(settings,
      metrics.measured(withRequestLogging(withLanguage(guarded, config.defaultLanguage), config.serviceName)));
    scope (exit)
      listener.stopListening();

    logServiceEvent("info", "listening", Json([
        "scheme": Json(config.usesTls ? "https" : "http"), "console": Json(config.consolePath), "host": Json(config.host), "port": Json(config.port), "storage": Json(config.storage),
        "security": Json(security.mode), "rest": Json(config.restPath), "odata": Json(config.odataPath),
        "fiori": Json(frontend.available ? "/app/index.html" : ""),
        "provisioning": Json(config.syncProvisioning ? "synchronous" : "asynchronous")
      ]));
    return runApplication();
  }

  /// Built-in roles and the first administrator (built-in login).
  void bootstrap(ServiceManagerContainer container) {
    auto config = container.config;
    if (container.security.generatedSecret)
      logServiceEvent("warn", "no jwtSecret configured: using a random secret, sessions end with this process",
        Json(["hint": Json("set SERVICE_MANAGER_JWT_SECRET (at least 32 characters)")]));
    auto password = container.bootstrap();
    if (password.length)
      logServiceEvent("warn", "created the first administrator with a generated password", Json([
          "tenant": Json(config.defaultTenant), "user": Json(config.adminUser), "password": Json(password),
          "hint": Json("change it after the first login")
        ]));
  }
}
