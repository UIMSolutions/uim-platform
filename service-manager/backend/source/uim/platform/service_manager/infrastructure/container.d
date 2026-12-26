/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server, the CLI and the GUI.
module uim.platform.service_manager.infrastructure.container;

import uim.platform.service_manager;

mixin(ShowModule!());

@safe:

class ServiceManagerContainer {
  ServiceManagerConfig config;
  IDocumentStore store;
  IClock clock;
  ServiceManagerRepositories repositories;
  ServiceManagerPorts ports;
  OperationTracker tracker;
  LoggingAuditTrail audit;
  IFileStorage fileStorage; /// contents of the stored files
  SecuritySetup security; /// authentication mode, token verifier and issuer
  ODataEngine engine; /// drives OData, REST, CLI and GUI

  /// gateway, store and clock may be injected (tests); defaults follow the configuration.
  this(ServiceManagerConfig config, IBrokerCatalogGateway gateway = null, IDocumentStore store = null, IClock clock = null) {
    this.config = config;
    this.store = store !is null ? store : createDocumentStore(config.storage, config.dataFile);
    this.clock = clock !is null ? clock : new SystemClock;
    setDefaultLanguage(config.defaultLanguage);
    if (gateway is null)
      gateway = new OsbCatalogClient(config.brokerApiVersion, config.brokerTimeoutSeconds);

    // driven adapters
    repositories = createRepositories(this.store);
    auto r = repositories;
    fileStorage = createFileStorage(config.storage, config.filesDirectory);
    audit = new LoggingAuditTrail(r.logs, this.clock);
    security = configureSecurity(config);
    auto hasher = new Pbkdf2PasswordHasher(config.passwordIterations);
    auto unitOfWork = cast(IServiceManagerUnitOfWork) this.store; // null: writes are persisted one by one

    // application
    tracker = new OperationTracker(r.operations, config.syncProvisioning ? ProvisioningMode.synchronous
        : ProvisioningMode.asynchronous);
    auto directory = new ResourceDirectory(r.platforms, r.brokers, r.offerings, r.plans, r.instances, r.bindings);
    auto quotas = new QuotaGuard(r.tenants, config.policy.providerTenant);

    ports.platforms = new ManagePlatformsUseCase(r.platforms, r.instances, r.labels);
    ports.brokers = new ManageServiceBrokersUseCase(r.brokers, r.offerings, r.plans, r.instances, r.labels);
    ports.offerings = new ManageServiceOfferingsUseCase(r.offerings, r.brokers, r.plans, r.labels);
    ports.plans = new ManageServicePlansUseCase(r.plans, r.offerings, r.instances, r.labels);
    ports.instances = new ManageServiceInstancesUseCase(r.instances, r.plans, r.offerings, r.brokers, r.platforms,
      r.bindings, r.labels, tracker, quotas);
    ports.bindings = new ManageServiceBindingsUseCase(r.bindings, r.instances, r.plans, r.offerings, r.brokers, r.labels,
      tracker, quotas);
    ports.operations = new ManageOperationsUseCase(r.operations, r.instances, r.bindings, r.labels);
    ports.labels = new ManageLabelsUseCase(r.labels, directory);
    ports.catalogSync = new SyncBrokerCatalogUseCase(r.brokers, r.offerings, r.plans, gateway);
    ports.statistics = new StatisticsService(r.platforms, r.brokers, r.offerings, r.plans, r.instances, r.bindings,
      r.operations, r.labels, quotas);

    // administration and header of the UI
    T wire(T, Args...)(Args extra) {
      return new T(repositories, this.clock, audit, unitOfWork, config.policy, extra);
    }

    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    if (security.loginEnabled) // changed roles and locks apply at once
      security.verifier = new CurrentRightsVerifier(security.verifier, access);
    ports.authentication = access;
    ports.users = access;
    ports.roles = wire!ManageRolesUseCase();
    ports.tenants = wire!ManageTenantsUseCase(ports.roles, ports.users, fileStorage);
    ports.files = wire!ManageFilesUseCase(fileStorage);
    ports.auditLog = wire!AuditLogUseCase();
    ports.notifications = new NotificationService(repositories, this.clock, config.policy);
    ports.search = new SearchService(repositories, config.policy);

    // one engine for all driving adapters; the HTTP server switches on scope enforcement
    engine = serviceManagerEngine(ports, this.clock, audit, config.maxPageSize);
  }

  /// The tenants of the workers: the configured, the provider and the active registered ones.
  string[] workerTenants() {
    auto tenants = config.catalogSyncTenants.dup;
    foreach (t; config.defaultTenant ~ ports.tenants.activeTenants())
      if (!tenants.canFind(t))
        tenants ~= t;
    return tenants;
  }

  /// First start: the built-in roles and, for the built-in login, the first
  /// administrator of the provider tenant. Returns the generated password
  /// ("" if one is configured or an administrator already exists).
  string bootstrap() {
    auto t = TenantId(config.defaultTenant);
    ports.roles.ensureBuiltInRoles(t);
    if (security.mode != "jwt")
      return "";
    auto password = config.adminPassword.length ? config.adminPassword : randomToken(12);
    auto created = ports.users.ensureAdministrator(t, config.adminUser, password);
    return created && config.adminPassword.length == 0 ? password : "";
  }
}
