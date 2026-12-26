/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// HTTP(S) server entry point (composition root): web console /ui, REST /api/v1,
/// OData v4, Fiori app.
module app;

import vibe.http.server : HTTPListener, HTTPServerRequest, HTTPServerResponse;
import uim.platform.kyma;

@safe:

version (unittest) {
} else {
  int main() {
    try {
      auto config = loadConfig();
      validateListeners(config);
      serve(config);
      return 0;
    } catch (Exception e) { // wrong configuration, port in use, …
      logError("kyma: cannot start: %s", e.msg);
      return 1;
    }
  }

  void serve(KymaConfig config) {
    configureLogging(config.logLevel);
    auto container = buildContainer(config);
    auto ports = container.ports;
    auto registry = new ResourceRegistry(ports);

    // ── Authentication and tenants ─────────────────────────────────────────
    SessionTokens tokens;
    final switch (config.authMode) {
    case AuthMode.jwt:
      if (config.jwtSecret.length == 0) {
        logWarn("No jwtSecret (KYMA_JWT_SECRET) configured: all sessions end when this process ends");
        config.jwtSecret = container.credentials.randomSecret(48);
      }
      tokens = new SessionTokens(config.jwtSecret, config.sessionTtlMinutes);
      auto initial = ports.tenantDirectory.bootstrap(config.adminUser, config.adminPassword);
      if (initial.length > 0)
        logWarn("Created the administrator '%s' of tenant '%s' with the initial password %s (shown only once)",
          config.adminUser, config.defaultTenant, initial);
      break;
    case AuthMode.xsuaa:
      ports.tenantDirectory.ensure(TenantId(config.defaultTenant), "Provider");
      break;
    case AuthMode.open:
      logWarn("authMode 'open': no authentication, use it for local development only");
      ports.tenantDirectory.ensure(TenantId(config.defaultTenant), "Provider");
      break;
    }
    // tenants that were only configured so far
    foreach (t; config.reconcileTenants)
      ports.tenantDirectory.ensure(TenantId(t));
    auto gate = new SecurityGate(config, ports, tokens);

    // After the bootstrap: the monitoring must not show the initial password.
    auto recentLog = RecentLog.attach();
    auto metrics = new RequestMetrics([["console", config.consolePath], ["rest", "/api/v1"], ["odata", config.odataPath]]);

    auto router = new URLRouter();

    // ── Small requests everywhere but for uploads ──────────────────────────
    auto uploadLimit = config.fileLimits.maxFileBytes + 1024 * 1024;
    router.any("*", bodyLimiter((string path) @safe {
        if (path == "/api/v1/files" || (config.consolePath.length > 0 && path == config.consolePath ~ "/files"))
          return uploadLimit;
        return path == "/api/v1/session/login" || path == config.consolePath ~ "/login" ? loginBodyLimit : defaultBodyLimit;
      }));

    // ── REST driving adapter (/api/v1) ─────────────────────────────────────
    new HealthController(config.serviceName).registerRoutes(router);
    new SessionController(gate, ports, config).registerRoutes(router);
    new ShellController(gate, ports).registerRoutes(router);
    new AdministrationController(gate, ports).registerRoutes(router);
    new FileController(gate, ports.files).registerRoutes(router);
    new MonitoringController(gate, metrics, recentLog).registerRoutes(router);
    new SaasCallbackController(gate, ports, config.subscriberUrlSuffix).registerRoutes(router);
    new KymaRestController(registry, gate).registerRoutes(router);

    // ── OData v4 driving adapter (SAP Fiori) ───────────────────────────────
    new KymaODataController(registry, config.odataPath, gate).registerRoutes(router);

    // ── Web console (tabler.io, htmx) ──────────────────────────────────────
    // On SAP BTP the approuter serves the Fiori app.
    auto frontend = new FrontendController(config.frontendDir);
    if (config.consolePath.length > 0) {
      auto fioriUrl = frontend.available || config.authMode == AuthMode.xsuaa ? "/index.html" : "";
      registerConsole(router, new WebContext(config, ports, gate, registry, fioriUrl), metrics, recentLog);
      if (!frontend.available)
        router.get("/", (HTTPServerRequest req, HTTPServerResponse res) @safe { res.redirect(config.consolePath); });
    }

    // ── Fiori app for local development (a catch-all: after all others) ────
    frontend.registerRoutes(router);

    // ── Background reconciler ──────────────────────────────────────────────
    auto worker = new ReconcileWorker(ports.reconciler, () {
      auto active = ports.tenantDirectory.activeTenants;
      return config.reconcileTenants.length == 0 ? active
        : active.filter!(t => config.reconcileTenants.canFind(t.value)).array;
    });
    worker.start(config.reconcileIntervalSeconds);

    HTTPListener[] listeners;
    scope (exit)
      foreach (l; listeners)
        l.stopListening();
    foreach (settings; listenerSettings(config, uploadLimit))
      listeners ~= listenHTTP(settings, metrics.measured(router));

    logInfo("%s listening on %s (storage=%s, config from %s)", config.serviceName, listenerText(config),
      config.storage, config.sources.join(" → "));
    if (config.consolePath.length > 0)
      logInfo("  Web    %s", config.consolePath);
    logInfo("  REST   /api/v1/{%s,files,statistics,reconcile,resources,health}",
      registry.adapters.map!(a => a.path).join(","));
    logInfo("  OData  %s  ($metadata)", config.odataPath);
    if (frontend.available)
      logInfo("  Fiori  /index.html  (%s)", config.frontendDir);

    runApplication();
  }
}
