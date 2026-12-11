/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server, the CLI and the GUI.
module uim.platform.customer_identity.infrastructure.container;

import uim.platform.customer_identity;
import uim.platform.customer_identity.presentation.odata.engine : customerIdentityEngine;

mixin(ShowModule!());

@safe:

class CidContainer {
  CidConfig config;
  StorageSetup storage;
  IDocumentStore store;
  ICidUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  CidRepositories repositories;
  CidPorts ports;
  HousekeepingMetrics metrics;
  ODataEngine engine; /// drives OData, REST, CLI and GUI
  SecuritySetup security; /// authentication mode, verifier and token issuer

  /// storage and clock may be injected (tests); defaults follow the
  /// configuration.
  this(CidConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediateCidUnitOfWork;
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
    auto commands = wire!ManageCommandsUseCase();
    auto executions = wire!ManageExecutionsUseCase(http);
    auto schedules = wire!ManageSchedulesUseCase();
    ports.catalogs = wire!ManageCatalogsUseCase(commands);
    ports.commands = commands;
    ports.inputSets = wire!ManageInputSetsUseCase();
    ports.executions = executions;
    ports.schedules = schedules;
    ports.triggers = wire!ManageTriggersUseCase();
    ports.accounts = wire!ManageAccountsUseCase(cast(IPasswordHasher) hasher, security.issuer,
      cast(ISecretGenerator) new RandomSecretGenerator);
    ports.housekeeping = wire!HousekeepingUseCase(executions, schedules);
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    auto roles = wire!ManageRolesUseCase();
    ports.roles = roles;
    ports.tenants = wire!ManageTenantsUseCase(cast(IManageRoles) roles, cast(IManageUsers) access);
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new CidStatisticsService(repositories, this.clock, p);
    ports.notifications = new NotificationService(repositories, this.clock, p);
    ports.search = new SearchService(repositories, p);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (CLI and GUI are trusted local adapters)
    engine = customerIdentityEngine(ports, this.clock, config.maxPageSize);
  }

  /// Built-in roles and the built-in catalogs of a tenant (idempotent).
  void bootstrapTenant(string tenant) {
    auto t = TenantId(tenant);
    ports.roles.ensureBuiltInRoles(t);
    ports.catalogs.loadBuiltIn(t, Caller.system());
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
