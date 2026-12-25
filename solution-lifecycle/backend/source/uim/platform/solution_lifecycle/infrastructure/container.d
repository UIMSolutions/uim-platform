/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server and the CLI.
module uim.platform.solution_lifecycle.infrastructure.container;

import uim.platform.solution_lifecycle;

mixin(ShowModule!());

@safe:

class SolutionLifecycleContainer {
  SolutionLifecycleConfig config;
  StorageSetup storage;
  IDocumentStore store;
  ISolutionLifecycleUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  SolutionLifecycleRepositories repositories;
  SolutionLifecyclePorts ports;
  HousekeepingMetrics metrics;
  IFileStorage fileStorage; /// bytes and metadata of the file storage
  IDeploymentGateway deployments; /// the deployer behind the operations
  ODataEngine engine; /// drives OData, REST and the CLI
  SecuritySetup security; /// authentication mode, verifier and token issuer

  /// storage, clock, deployer and file storage may be injected (tests); defaults follow the configuration.
  this(SolutionLifecycleConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null,
    IDeploymentGateway deployments = null, IFileStorage files = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediateSolutionLifecycleUnitOfWork;
    this.clock = clock !is null ? clock : new SystemClock;
    metrics = new HousekeepingMetrics;

    // driven adapters
    repositories = createRepositories(store);
    this.deployments = deployments !is null ? deployments : new SimulatedDeploymentGateway;
    audit = new LoggingAuditTrail(config.persistAuditLog ? repositories.logs : null, this.clock);

    // security (token verification and issuing, password hashing)
    security = configureSecurity(config);
    auto hasher = new Pbkdf2PasswordHasher(config.passwordIterations);

    // application
    auto p = config.policy;
    T wire(T, Args...)(Args extra) {
      return new T(repositories, this.clock, audit, unitOfWork, p, extra);
    }

    ports.archives = wire!ManageArchivesUseCase();
    auto lifecycle = wire!SolutionLifecycleUseCase(this.deployments);
    ports.solutions = lifecycle;
    ports.operations = lifecycle;
    ports.housekeeping = wire!HousekeepingUseCase();
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    auto roles = wire!ManageRolesUseCase();
    ports.roles = roles;
    fileStorage = files !is null ? files : createFileStorage(config.storage.kind, config.fileStorageDir);
    ports.files = new ManageFilesUseCase(fileStorage, ports.archives, this.clock, audit, config.maxFileBytes);
    ports.tenants = wire!ManageTenantsUseCase(cast(IManageRoles) roles, cast(IManageUsers) access, fileStorage);
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new SolutionLifecycleStatisticsService(repositories, this.clock, p);
    ports.notifications = new NotificationService(repositories, this.clock, p);
    ports.search = new SearchService(repositories, p);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (the CLI is a trusted local adapter)
    engine = solutionLifecycleEngine(ports, this.clock, config.maxPageSize);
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
