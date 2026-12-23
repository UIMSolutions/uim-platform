/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// HTTP server entry point (composition root):
///   REST    /api/v1/health-fhir/...          (patients, records, master data, tenants, notifications, search, statistics, users, roles, logs)
///   FHIR    /fhir/R4/...                   (HL7 FHIR R4: read, search, create, update, delete, $everything)
///   OData   /odata/v4/health-fhir            ($metadata, $batch — SAP Fiori)
///   Fiori   /app/index.html                 (local development; approuter on BTP)
///   Console /ui                             (tabler.io + htmx: patients, records, master data, file storage,
///                                            users, roles, rights matrix, audit log; English and German)
///   Files   /api/v1/health-fhir/files       (file storage: documents of patients and the tenant)
///   Auth    /auth/config, /auth/login, /auth/me, /auth/password, /auth/logout (built-in JWT login)
///   Health  /health, /api/v1/health
/// Every request runs in the language of its Accept-Language header (en, de);
/// requests of suspended tenants are refused with 403 (multi tenancy).
module app;

import vibe.core.core : runApplication;
import vibe.http.router : URLRouter;
import vibe.http.server : HTTPServerRequest, HTTPServerResponse, HTTPServerSettings, listenHTTP;
import uim.platform.health_fhir;

@safe:

version (unittest) {
} else {
  int main() {
    auto config = loadHealthFhirConfig();
    auto container = new HealthFhirContainer(config);
    auto security = container.security;
    container.engine.enforceScopes = security.requireAuthentication;
    foreach (tenant; tenantsToBootstrap(config))
      container.bootstrapTenant(tenant);
    if (security.mode == "jwt")
      bootstrapLogin(container);

    auto router = new URLRouter;
    new HealthFhirHealthController(config, container.storage.location, security.mode, container.metrics)
      .registerRoutes(router, config.apiPath);
    new AuthController(container.ports, security, config.defaultLanguage).registerRoutes(router);
    auto api = new HealthFhirApiController(container.engine, container.ports, security, config.apiPath, config.serviceVersion,
      config.maxRequestBytes, capabilitiesJson(config.storage.kind, security.mode, config.policy));
    api.maxFileBody = config.maxFileBytes;
    api.registerRoutes(router);

    new FhirController(container.ports, security, config.fhirPath, config.serviceVersion, config.maxPageSize,
      config.maxRequestBytes).registerRoutes(router);

    auto odata = new ODataController(container.engine, config.odataPath, config.defaultTenant);
    odata.verifier = security.verifier;
    odata.requireAuthentication = security.requireAuthentication;
    odata.maxBodySize = config.maxRequestBytes;
    odata.registerRoutes(router);

    auto frontend = new FrontendController(config.frontendDir);
    frontend.registerRoutes(router);
    // "/" opens the Fiori app; without it the web console
    if (config.webConsole) {
      new WebConsoleController(container.ports, security, config.defaultLanguage,
        frontend.available ? "/app/index.html" : "").registerRoutes(router);
      if (!frontend.available)
        router.get("/", (HTTPServerRequest req, HTTPServerResponse res) { res.redirect("/ui"); });
    }

    auto worker = new HousekeepingWorker(container.ports, config.workerTenants, container.metrics);
    worker.start(config.housekeepingIntervalSeconds);

    auto settings = new HTTPServerSettings;
    settings.port = config.port;
    settings.bindAddresses = [config.host];
    settings.maxRequestSize = serverRequestLimit(config);
    auto ports = container.ports;
    auto guarded = withTenantGuard(&router.handleRequest, security, (TenantId t) => ports.tenants.isActive(t),
      [config.apiPath ~ "/health", config.fhirPath ~ "/metadata"], config.fhirPath);
    auto listener = listenHTTP(settings, withRequestLogging(withLanguage(guarded, config.defaultLanguage),
      config.serviceName));
    scope (exit)
      listener.stopListening();

    container.audit.record("service.started", TenantId(config.defaultTenant), UserId(systemActor), config.serviceName,
      Json(["version": Json(config.serviceVersion), "security": Json(security.mode), "storage": Json(config.storage.kind)]));
    logServiceEvent("info", "listening", Json([
        "host": Json(config.host), "port": Json(config.port), "storage": Json(config.storage.kind),
        "location": Json(maskUriCredentials(container.storage.location)), "security": Json(security.mode),
        "api": Json(config.apiPath ~ "/health-fhir"), "odata": Json(config.odataPath), "fhirApi": Json(config.fhirPath),
        "fiori": Json(frontend.available ? "/app/index.html" : ""),
        "console": Json(config.webConsole ? "/ui" : ""), "files": Json(container.fileStorage.location),
        "language": Json(config.defaultLanguage),
        "sources": Json(config.sources.map!(s => Json(s)).array)
      ]));
    return runApplication();
  }

  /// The default tenant and the worker tenants get the built-in roles.
  string[] tenantsToBootstrap(const HealthFhirConfig config) {
    string[] tenants = [config.defaultTenant];
    foreach (t; config.workerTenants)
      if (!tenants.canFind(t))
        tenants ~= t;
    return tenants;
  }

  /// jwt mode: warn about a generated secret, create the first administrator.
  void bootstrapLogin(HealthFhirContainer container) {
    auto config = container.config;
    if (container.security.generatedSecret)
      logServiceEvent("warning", "no jwtSecret configured: using a random secret, tokens end with this process",
        Json(["hint": Json("set HEALTHFHIR_JWT_SECRET (>= 32 characters)")]));
    auto password = config.adminPassword;
    auto generated = password.length == 0;
    if (generated)
      password = randomToken(12);
    if (container.ports.users.ensureAdministrator(TenantId(config.defaultTenant), config.adminUser, password))
      logServiceEvent("warning", "created the administrator of the built-in login", Json([
          "tenant": Json(config.defaultTenant), "user": Json(config.adminUser),
          "password": Json(generated ? password : "(from adminPassword)"),
          "hint": Json("change it: POST /auth/password or uim-health-fhir-cli passwd")
        ]));
  }
}
