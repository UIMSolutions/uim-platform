/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server, the CLI and the GUI.
module uim.platform.redis.infrastructure.container;

import uim.platform.redis;
import uim.platform.redis.presentation.odata.engine : redisEngine;

mixin(ShowModule!());

@safe:

class RdsContainer {
  RdsConfig config;
  StorageSetup storage;
  IDocumentStore store;
  IRdsUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  RdsRepositories repositories;
  RdsPorts ports;
  HousekeepingMetrics metrics;
  ODataEngine engine; /// drives OData, REST, CLI and GUI
  SecuritySetup security; /// authentication mode, verifier and token issuer

  /// storage / clock may be injected (tests); defaults follow the configuration.
  this(RdsConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediateRdsUnitOfWork;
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

    ports.carriers = wire!ManageCarriersUseCase();
    ports.locations = wire!ManageLocationsUseCase();
    ports.freightOrders = wire!ManageFreightOrdersUseCase();
    ports.shipments = wire!ManageShipmentsUseCase();
    ports.deliveries = wire!ManageDeliveriesUseCase();
    ports.deliveryItems = wire!ManageDeliveryItemsUseCase();
    ports.warehouseOrders = wire!ManageWarehouseOrdersUseCase();
    ports.warehouseTasks = wire!ManageWarehouseTasksUseCase();
    ports.housekeeping = wire!HousekeepingUseCase();
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    ports.roles = wire!ManageRolesUseCase();
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new RdsStatisticsService(repositories, this.clock);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (CLI and GUI are trusted local adapters)
    engine = redisEngine(ports, this.clock, config.maxPageSize);
  }

  /// Built-in roles of a tenant (idempotent).
  void bootstrapTenant(string tenant) {
    ports.roles.ensureBuiltInRoles(TenantId(tenant));
  }
}
