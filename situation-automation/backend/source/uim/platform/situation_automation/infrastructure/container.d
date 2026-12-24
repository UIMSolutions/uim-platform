/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server and the CLI.
module uim.platform.situation_automation.infrastructure.container;

import uim.platform.situation_automation;

mixin(ShowModule!());

@safe:

class SituationAutomationContainer {
  SituationAutomationConfig config;
  StorageSetup storage;
  IDocumentStore store;
  ISituationAutomationUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  SituationAutomationRepositories repositories;
  SituationAutomationPorts ports;
  HousekeepingMetrics metrics;
  IFileContentStore fileContents; /// bytes of the stored files
  ODataEngine engine; /// drives OData, REST and the CLI
  SecuritySetup security; /// authentication mode, verifier and token issuer

  /// storage and clock may be injected (tests); defaults follow the configuration.
  this(SituationAutomationConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null,
    IFileContentStore fileContents = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediateSituationAutomationUnitOfWork;
    this.clock = clock !is null ? clock : new SystemClock;
    metrics = new HousekeepingMetrics;

    // driven adapters
    repositories = createRepositories(store);
    this.fileContents = fileContents !is null ? fileContents
      : createFileContentStore(config.fileStore, storage.kind, config.fileDirectory);
    audit = new LoggingAuditTrail(config.persistAuditLog ? repositories.logs : null, this.clock);

    // security (token verification and issuing, password hashing)
    security = configureSecurity(config);
    auto hasher = new Pbkdf2PasswordHasher(config.passwordIterations);

    // application
    auto p = config.policy;
    T wire(T, Args...)(Args extra) {
      return new T(repositories, this.clock, audit, unitOfWork, p, extra);
    }

    ports.templates = wire!ManageTemplatesUseCase();
    ports.situations = wire!ManageSituationsUseCase();
    ports.actions = wire!ManageActionsUseCase();
    ports.rules = wire!ManageRulesUseCase();
    ports.housekeeping = wire!HousekeepingUseCase();
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    auto roles = wire!ManageRolesUseCase();
    ports.roles = roles;
    auto tenants = wire!ManageTenantsUseCase(cast(IManageRoles) roles, cast(IManageUsers) access);
    tenants.fileContents = this.fileContents;
    ports.tenants = tenants;
    ports.files = wire!ManageFilesUseCase(this.fileContents);
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new SituationAutomationStatisticsService(repositories, this.clock, p);
    ports.notifications = new NotificationService(repositories, this.clock, p);
    ports.search = new SearchService(repositories, p);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (the CLI is a trusted local adapter)
    engine = situationAutomationEngine(ports, this.clock, config.maxPageSize);
  }

  /// Built-in roles of a tenant (idempotent).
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
