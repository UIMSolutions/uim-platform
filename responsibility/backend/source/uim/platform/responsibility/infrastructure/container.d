/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server, the CLI and the GUI.
module uim.platform.responsibility.infrastructure.container;

import uim.platform.responsibility;
import uim.platform.responsibility.presentation.odata.engine : responsibilityEngine;

mixin(ShowModule!());

@safe:

class RspContainer {
  RspConfig config;
  StorageSetup storage;
  IDocumentStore store;
  IRspUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  RspRepositories repositories;
  RspPorts ports;
  HousekeepingMetrics metrics;
  ODataEngine engine; /// drives OData, REST, CLI and GUI
  SecuritySetup security; /// authentication mode, verifier and token issuer

  /// storage / clock may be injected (tests); defaults follow the configuration.
  this(RspConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediateRspUnitOfWork;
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

    ports.categories = wire!ManageCategoriesUseCase();
    ports.teamTypes = wire!ManageTeamTypesUseCase();
    ports.teams = wire!ManageTeamsUseCase();
    ports.members = wire!ManageMembersUseCase();
    ports.functions = wire!ManageFunctionsUseCase();
    ports.contexts = wire!ManageContextsUseCase();
    ports.rules = wire!ManageRulesUseCase();
    ports.definitions = wire!ManageDefinitionsUseCase();
    ports.determination = wire!DetermineAgentsUseCase();
    ports.determinationLogs = wire!DeterminationLogsUseCase();
    ports.housekeeping = wire!HousekeepingUseCase();
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    ports.roles = wire!ManageRolesUseCase();
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new RspStatisticsService(repositories, this.clock);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (CLI and GUI are trusted local adapters)
    engine = responsibilityEngine(ports, this.clock, config.maxPageSize);
  }

  /// Built-in roles of a tenant (idempotent).
  void bootstrapTenant(string tenant) {
    ports.roles.ensureBuiltInRoles(TenantId(tenant));
  }
}
