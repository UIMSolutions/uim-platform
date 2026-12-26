/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// HTTP server entry point (composition root): web console /ui, REST /api/v1,
/// vibe.d REST interface /rest/v1, OData v4 and the Fiori app.
module app;

import vibe.stream.tls : createTLSContext, TLSContextKind;
import uim.platform.agentry;

@safe:

version (unittest) {
} else {
  void main() {
    auto config = loadConfig();
    configureLogging(config.logLevel);
    validateConfig(config);
    auto container = buildContainer(config);
    auto ports = container.ports;

    if (config.authMode == "open")
      logWarn("agentry: authMode is 'open' — every caller has all authorizations. Use this for local development only.");
    if (config.authMode == "jwt" && config.jwtSecret.length == 0)
      logWarn("agentry: no jwtSecret configured — all sessions end when the server stops");
    auto initialPassword = container.bootstrap();
    if (initialPassword.length)
      logWarn("agentry: created administrator '%s' in tenant '%s' with the initial password %s (to be changed at the first login)",
        config.adminUser, config.provider, initialPassword);

    // After the bootstrap: the log on the monitoring page must not show the initial password.
    auto recentLog = RecentLog.attach();
    auto metrics = new RequestMetrics([["console", config.consolePath], ["rest", config.apiPath], ["rest", config.restPath],
        ["odata", config.odataPath], ["login", "/auth"], ["health", "/api/v1/health"]]);

    // Everything registered on `api` is only reachable through the security gate.
    auto api = new URLRouter();
    auto router = new URLRouter();
    auto gate = container.gate;

    // ── Small requests everywhere but for uploads ─────────────────────────
    auto uploadLimit = (config.maxFileMb + 1) * 1024L * 1024;
    router.any("*", bodyLimiter((string path) @safe {
        if (path == config.apiPath ~ "/files" || (config.consolePath.length && path == config.consolePath ~ "/files"))
          return uploadLimit;
        return path == "/auth/login" || path == config.consolePath ~ "/login" ? loginBodyLimit : defaultBodyLimit;
      }));

    // ── REST driving adapters (/api/v1/agentry) ───────────────────────────
    new MobileApplicationController(ports.mobileApplications, config.apiPath).registerRoutes(api);
    new AppDefinitionController(ports.appDefinitions, config.apiPath).registerRoutes(api);
    new AppVersionController(ports.appVersions, config.apiPath).registerRoutes(api);
    new DeviceController(ports.devices, config.apiPath).registerRoutes(api);
    new SyncSessionController(ports.syncSessions, config.apiPath).registerRoutes(api);
    new BackendConnectionController(ports.backendConnections, config.apiPath).registerRoutes(api);
    new DeploymentController(ports.deployments, config.apiPath).registerRoutes(api);
    new FileController(ports.files, config.apiPath).registerRoutes(api);
    new MonitoringController(metrics, recentLog, ports.tenants, config.apiPath).registerRoutes(api);
    foreach (name, adapter; resourceAdapters(ports))
      new ResourceController(adapter, config.apiPath, restSegment(name)).registerRoutes(api);
    new ShellController(ports, config.apiPath).registerRoutes(api);

    // ── vibe.d REST interface (/rest/v1/agentry/app-definitions) ──────────
    api.registerRestInterface(new AppDefinitionService(ports.appDefinitions),
      config.restPath.stripRight("/") ~ "/app-definitions");

    // ── OData v4 driving adapter (SAP Fiori) ──────────────────────────────
    new AgentryODataController(ports, config.odataPath).registerRoutes(api);

    // ── Public: health, login; the rest behind the gate ───────────────────
    new HealthController(config.serviceName).registerRoutes(router);
    auto session = new SessionController(ports, config);
    session.registerPublicRoutes(router);
    session.registerRoutes(api);
    string[] roots = [config.apiPath, config.restPath, config.odataPath, "/auth"];
    if (config.authMode == "xsuaa") {
      new SaasCallbackController(ports.tenants, config.provider, config.tenantUrlSuffix).registerRoutes(api);
      roots ~= "/callback";
    }
    foreach (root; roots) {
      router.any(root.stripRight("/"), gate.protect(api));
      router.any(root.stripRight("/") ~ "/*", gate.protect(api));
    }

    // ── Web console (tabler.io, htmx) and the Fiori app ───────────────────
    // On SAP BTP the approuter serves the Fiori app.
    auto frontend = new FrontendController(config.frontendDir);
    if (config.consolePath.length) {
      auto fioriUrl = frontend.available || config.authMode == "xsuaa" ? "/index.html" : "";
      new WebConsoleController(ports, config, gate, metrics, recentLog, fioriUrl).registerRoutes(router);
      if (!frontend.available)
        router.get("/", (HTTPServerRequest req, HTTPServerResponse res) @safe { res.redirect(config.consolePath); });
    }
    frontend.registerRoutes(router);

    // ── Background worker ─────────────────────────────────────────────────
    auto watchdog = new SyncWatchdogWorker(ports.syncSessions, () => (ports.tenants.activeTenants ~ config.watchdogTenants).sort.uniq.array, config.syncTimeoutMinutes);
    watchdog.start(config.watchdogIntervalMinutes);

    auto settings = new HTTPServerSettings();
    settings.port = config.port;
    settings.bindAddresses = [config.host];
    settings.maxRequestSize = uploadLimit; // bodyLimiter keeps all other requests small
    if (config.usesTls) {
      settings.tlsContext = createTLSContext(TLSContextKind.server);
      settings.tlsContext.useCertificateChainFile(config.tlsCertFile);
      settings.tlsContext.usePrivateKeyFile(config.tlsKeyFile);
    }
    auto listener = listenHTTP(settings, metrics.measured(router));
    scope (exit)
      listener.stopListening();

    logInfo("%s listening on %s://%s:%d (storage=%s, config from %s)", config.serviceName,
      config.usesTls ? "https" : "http", config.host, config.port, config.storage, config.sources.join(" → "));
    logInfo("  Login  %s", config.authMode);
    if (config.consolePath.length)
      logInfo("  Web    %s", config.consolePath);
    logInfo("  REST   %s/{mobile-applications,app-definitions,app-versions,devices,sync-sessions,backend-connections,deployments,…}",
      config.apiPath);
    logInfo("  REST   %s/app-definitions  (vibe.d REST interface)", config.restPath);
    logInfo("  OData  %s  ($metadata)", config.odataPath);
    logInfo("  Health /api/v1/health");
    if (frontend.available)
      logInfo("  Fiori  /index.html  (%s)", config.frontendDir);

    runApplication();
  }
}
