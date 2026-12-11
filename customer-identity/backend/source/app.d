/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// HTTP server entry point (composition root):
///   REST    /api/v1/customer-identity/...  (projects, templates, devspaces, bindings, generations,
///                                    pipelines, jobs, deployments, tenants, notifications,
///                                    search, users, roles, logs)
///   OData   /odata/v4/customer-identity    ($metadata, $batch — SAP Fiori)
///   Fiori   /app/index.html                 (local development; approuter on BTP)
///   Auth    /auth/config, /auth/login, /auth/me, /auth/password, /auth/logout (built-in JWT login)
///   Health  /health, /api/v1/health
/// Every request runs in the language of its Accept-Language header (en, de);
/// requests of suspended tenants are refused with 403 (multi tenancy).
module app;

import uim.platform.customer_identity;

@safe:

version (unittest) {
} else {
  int main() {
    auto config = loadCidConfig();
    auto container = new CidContainer(config);
    auto security = container.security;
    container.engine.enforceScopes = security.requireAuthentication;
    foreach (tenant; tenantsToBootstrap(config))
      container.bootstrapTenant(tenant);
    if (security.mode == "jwt")
      bootstrapLogin(container);
    if (container.secretKey.generated)
      logServiceEvent("warning", container.secretKey.source == "random"
          ? "no secretKey configured: client secrets are sealed with a random key of this process"
          : "a new secret key file was created: back it up, the client secrets cannot be read without it",
        Json(["keyFile": Json(container.secretKey.source), "hint": Json("set CUSTOMER_IDENTITY_SECRET_KEY (>= 32 characters)")]));
    if (config.policy.revealCodes)
      logServiceEvent("warning", "revealCodes is on: verification and reset codes are returned to the callers",
        Json(["hint": Json("development and tests only")]));

    auto router = new URLRouter;
    new CidHealthController(config, container.storage.location, security.mode, container.metrics)
      .registerRoutes(router, config.apiPath);
    new AuthController(container.ports, security, config.defaultLanguage).registerRoutes(router);
    new CidApiController(container.engine, container.ports, security, config.apiPath, config.serviceVersion,
      config.maxRequestBytes, capabilitiesJson(config.storage.kind, security.mode, config.policy)).registerRoutes(router);

    auto odata = new ODataController(container.engine, config.odataPath, config.defaultTenant);
    odata.verifier = security.verifier;
    odata.requireAuthentication = security.requireAuthentication;
    odata.maxBodySize = config.maxRequestBytes;
    odata.registerRoutes(router);

    auto frontend = new FrontendController(config.frontendDir);
    frontend.registerRoutes(router);

    auto worker = new HousekeepingWorker(container.ports, config.workerTenants, container.metrics);
    worker.start(config.housekeepingIntervalSeconds);

    auto settings = new HTTPServerSettings;
    settings.port = config.port;
    settings.bindAddresses = [config.host];
    settings.maxRequestSize = config.maxRequestBytes;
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
        "api": Json(config.apiPath ~ "/customer-identity"), "odata": Json(config.odataPath),
        "fiori": Json(frontend.available ? "/app/index.html" : ""), "language": Json(config.defaultLanguage),
        "sources": Json(config.sources.map!(s => Json(s)).array)
      ]));
    return runApplication();
  }

  /// The default tenant and the worker tenants get the built-in roles and the default site policy.
  string[] tenantsToBootstrap(const CidConfig config) {
    string[] tenants = [config.defaultTenant];
    foreach (t; config.workerTenants)
      if (!tenants.canFind(t))
        tenants ~= t;
    return tenants;
  }

  /// jwt mode: warn about a generated secret, create the first administrator.
  void bootstrapLogin(CidContainer container) {
    auto config = container.config;
    if (container.security.generatedSecret)
      logServiceEvent("warning", "no jwtSecret configured: using a random secret, tokens end with this process",
        Json(["hint": Json("set CUSTOMER_IDENTITY_JWT_SECRET (>= 32 characters)")]));
    auto password = config.adminPassword;
    auto generated = password.length == 0;
    if (generated)
      password = randomToken(12);
    if (container.ports.users.ensureAdministrator(TenantId(config.defaultTenant), config.adminUser, password))
      logServiceEvent("warning", "created the administrator of the built-in login", Json([
          "tenant": Json(config.defaultTenant), "user": Json(config.adminUser),
          "password": Json(generated ? password : "(from adminPassword)"),
          "hint": Json("change it: POST /auth/password or uim-customer-identity-cli passwd")
        ]));
  }
}
