/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server, the CLI and the GUI.
module uim.platform.feature_flags.infrastructure.container;

import uim.platform.feature_flags;
import uim.platform.feature_flags.presentation.odata.engine : featureFlagsEngine;

mixin(ShowModule!());

@safe:

class FflContainer {
  FflConfig config;
  StorageSetup storage;
  IDocumentStore store;
  IFflUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  FflRepositories repositories;
  FflPorts ports;
  HousekeepingMetrics metrics;
  IEvaluationCounter counter; /// evaluations counted in memory
  ODataEngine engine; /// drives OData, REST, CLI and GUI
  SecuritySetup security; /// authentication mode, verifier and token issuer

  /// storage and clock may be injected (tests); defaults follow the
  /// configuration.
  this(FflConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediateFflUnitOfWork;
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

    counter = new MemoryEvaluationCounter;
    ports.instances = wire!ManageInstancesUseCase();
    ports.flags = wire!ManageFlagsUseCase(counter);
    ports.rules = wire!ManageRulesUseCase(counter);
    ports.evaluation = wire!EvaluateFlagsUseCase(counter);
    ports.housekeeping = wire!HousekeepingUseCase(counter);
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    ports.roles = wire!ManageRolesUseCase();
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new FflStatisticsService(repositories, this.clock, counter);
    ports.notifications = new NotificationService(repositories, this.clock, counter, p);
    ports.search = new SearchService(repositories);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (CLI and GUI are trusted local adapters)
    engine = featureFlagsEngine(ports, this.clock, config.maxPageSize);
  }

  /// Write the evaluations counted in memory of every tenant (end of a CLI
  /// command, shutdown of the server).
  void flushEvaluations() {
    foreach (t; counter.tenants)
      ports.housekeeping.run(TenantId(t), UserId(systemActor));
  }

  /// Built-in roles of a tenant (idempotent).
  void bootstrapTenant(string tenant) {
    ports.roles.ensureBuiltInRoles(TenantId(tenant));
  }
}
