/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server, the CLI and the GUI.
module uim.platform.automation_pilot.infrastructure.container;

import uim.platform.automation_pilot;
import uim.platform.automation_pilot.presentation.odata.engine : automationPilotEngine;

mixin(ShowModule!());

@safe:

class AplContainer {
  AplConfig config;
  StorageSetup storage;
  IDocumentStore store;
  IAplUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  AplRepositories repositories;
  AplPorts ports;
  HousekeepingMetrics metrics;
  ODataEngine engine; /// drives OData, REST, CLI and GUI
  SecuritySetup security; /// authentication mode, verifier and token issuer

  /// storage and clock may be injected (tests); defaults follow the
  /// configuration.
  this(AplConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediateAplUnitOfWork;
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

    auto deployments = wire!ManageDeploymentsUseCase();
    auto pipelines = wire!ManagePipelinesUseCase();
    auto jobs = wire!ManageJobsUseCase(deployments);
    auto devSpaces = wire!ManageDevSpacesUseCase();
    ports.projects = wire!ManageProjectsUseCase();
    ports.templates = wire!ManageTemplatesUseCase();
    ports.devSpaces = devSpaces;
    ports.bindings = wire!ManageBindingsUseCase();
    ports.generations = wire!ManageGenerationsUseCase();
    ports.pipelines = pipelines;
    ports.jobs = jobs;
    ports.deployments = deployments;
    ports.housekeeping = wire!HousekeepingUseCase(jobs, devSpaces, pipelines);
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    auto roles = wire!ManageRolesUseCase();
    ports.roles = roles;
    ports.tenants = wire!ManageTenantsUseCase(cast(IManageRoles) roles, cast(IManageUsers) access);
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new AplStatisticsService(repositories, this.clock, p);
    ports.notifications = new NotificationService(repositories, this.clock, p);
    ports.search = new SearchService(repositories, p);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (CLI and GUI are trusted local adapters)
    engine = automationPilotEngine(ports, this.clock, config.maxPageSize);
  }

  /// Built-in roles and the template catalog of a tenant (idempotent).
  void bootstrapTenant(string tenant) {
    auto t = TenantId(tenant);
    ports.roles.ensureBuiltInRoles(t);
    if (ports.templates.list(t, Caller.system()).length == 0)
      ports.templates.loadCatalog(t, Caller.system());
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
