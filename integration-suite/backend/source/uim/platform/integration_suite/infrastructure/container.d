/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server, the CLI and the GUI.
module uim.platform.integration_suite.infrastructure.container;

import uim.platform.integration_suite;
import uim.platform.integration_suite.presentation.odata.engine : integrationSuiteEngine;

mixin(ShowModule!());

@safe:

class IsuContainer {
  IsuConfig config;
  StorageSetup storage;
  IDocumentStore store;
  IIsuUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  IsuRepositories repositories;
  IsuPorts ports;
  HousekeepingMetrics metrics;
  ODataEngine engine; /// drives OData, REST, CLI and GUI
  SecuritySetup security; /// authentication mode, verifier and token issuer
  IFileStorage fileStorage; /// bytes and metadata of the file storage

  /// storage, clock and file storage may be injected (tests); defaults
  /// follow the configuration.
  this(IsuConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null, IFileStorage files = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediateIsuUnitOfWork;
    this.clock = clock !is null ? clock : new SystemClock;
    metrics = new HousekeepingMetrics;

    // driven adapters
    repositories = createRepositories(store);
    audit = new LoggingAuditTrail(config.persistAuditLog ? repositories.logs : null, this.clock);

    // security (token verification and issuing, password hashing)
    security = configureSecurity(config);
    auto hasher = new Pbkdf2PasswordHasher(config.passwordIterations);

    // application
    auto p = config.policy;
    T wire(T, Args...)(Args extra) {
      return new T(repositories, this.clock, audit, unitOfWork, p, extra);
    }

    IHttpGateway http = config.allowOutboundHttp ? cast(IHttpGateway) new VibeHttpGateway(config.httpTimeoutSeconds)
      : cast(IHttpGateway) new SimulatedHttpGateway;
    auto webhooks = wire!WebhookDispatcher(http);
    ports.packages = wire!ManagePackagesUseCase(webhooks);
    auto flows = wire!ManageFlowsUseCase(webhooks);
    ports.flows = flows;
    ports.mappings = wire!ManageMappingsUseCase();
    ports.messages = wire!MonitorMessagesUseCase(flows);
    ports.apiProxies = wire!ManageApiProxiesUseCase(webhooks);
    ports.apiProducts = wire!ManageApiProductsUseCase();
    ports.queues = wire!ManageQueuesUseCase(webhooks);
    ports.subscriptions = wire!ManageSubscriptionsUseCase();
    ports.partners = wire!ManagePartnersUseCase();
    ports.webhooks = wire!ManageWebhooksUseCase(webhooks);
    ports.accounts = wire!ManageAccountsUseCase(cast(IPasswordHasher) hasher, security.issuer,
      cast(ISecretGenerator) new RandomSecretGenerator);
    ports.housekeeping = wire!HousekeepingUseCase();
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    auto roles = wire!ManageRolesUseCase();
    ports.roles = roles;
    fileStorage = files !is null ? files : createFileStorage(config.storage.kind, config.fileStorageDir);
    ports.files = new ManageFilesUseCase(fileStorage, ports.packages, this.clock, audit, config.maxFileBytes);
    ports.tenants = wire!ManageTenantsUseCase(cast(IManageRoles) roles, cast(IManageUsers) access, fileStorage);
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new IsuStatisticsService(repositories, this.clock, p);
    ports.notifications = new NotificationService(repositories, this.clock, p);
    ports.search = new SearchService(repositories, p);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (CLI and GUI are trusted local adapters)
    engine = integrationSuiteEngine(ports, this.clock, config.maxPageSize);
  }

  /// The built-in roles of a tenant (idempotent).
  void bootstrapTenant(string tenant) {
    ports.roles.ensureBuiltInRoles(TenantId(tenant));
  }

  /// The tenants of the worker: the configured ones plus the active
  /// tenants of the registry.
  string[] workerTenants() {
    auto tenants = config.workerTenants.dup;
    foreach (t; ports.tenants.activeTenants())
      if (!tenants.canFind(t))
        tenants ~= t;
    return tenants;
  }
}
