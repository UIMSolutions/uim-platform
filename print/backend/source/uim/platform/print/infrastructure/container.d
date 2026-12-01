/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server, the CLI and the GUI.
module uim.platform.print.infrastructure.container;

import uim.platform.print;
import uim.platform.print.presentation.odata.engine : printEngine;

mixin(ShowModule!());

@safe:

class PrtContainer {
  PrtConfig config;
  StorageSetup storage;
  IDocumentStore store;
  IPrtUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  PrtRepositories repositories;
  PrtPorts ports;
  HousekeepingMetrics metrics;
  ODataEngine engine; /// drives OData, REST, CLI and GUI
  SecuritySetup security; /// authentication mode, verifier and token issuer

  /// storage / clock may be injected (tests); defaults follow the configuration.
  this(PrtConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediatePrtUnitOfWork;
    this.clock = clock !is null ? clock : new SystemClock;
    metrics = new HousekeepingMetrics;

    // driven adapters
    repositories = createRepositories(store);
    audit = new LoggingAuditTrail(config.persistAuditLog ? repositories.logs : null, this.clock);

    // security (token verification and issuing, password hashing, client tokens)
    security = configureSecurity(config);
    auto hasher = new Pbkdf2PasswordHasher(config.passwordIterations);
    IClientTokenService clientTokens = new Sha256ClientTokenService;

    // application
    auto p = config.policy;
    T wire(T, Args...)(Args extra) {
      return new T(repositories, this.clock, audit, unitOfWork, p, extra);
    }

    ports.queues = wire!ManageQueuesUseCase();
    ports.printers = wire!ManagePrintersUseCase();
    auto documents = wire!ManageDocumentsUseCase();
    ports.documents = documents;
    ports.clients = wire!ManageClientsUseCase(clientTokens);
    ports.tasks = wire!ManageTasksUseCase(cast(IManageDocuments) documents);
    ports.clientProtocol = wire!ClientProtocolUseCase(clientTokens);
    ports.housekeeping = wire!HousekeepingUseCase();
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    ports.roles = wire!ManageRolesUseCase();
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new PrtStatisticsService(repositories, this.clock, p);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (CLI and GUI are trusted local adapters)
    engine = printEngine(ports, this.clock, config.maxPageSize, p.clientTimeoutSeconds);
  }

  /// Built-in roles of a tenant (idempotent).
  void bootstrapTenant(string tenant) {
    ports.roles.ensureBuiltInRoles(TenantId(tenant));
  }
}
