/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server, the CLI and the GUI.
module uim.platform.alert_notification.infrastructure.container;

import uim.platform.alert_notification;
import uim.platform.alert_notification.presentation.odata.engine : alertNotificationEngine;

mixin(ShowModule!());

@safe:

class AnsContainer {
  AnsConfig config;
  StorageSetup storage;
  IDocumentStore store;
  IAnsUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  AnsRepositories repositories;
  AnsPorts ports;
  HousekeepingMetrics metrics;
  IDeliveryChannel channel; /// endpoints of the actions
  DeliveryDispatcher dispatcher; /// routing, retries, fallbacks
  ODataEngine engine; /// drives OData, REST, CLI and GUI
  SecuritySetup security; /// authentication mode, verifier and token issuer

  /// storage, clock and delivery channel may be injected (tests); defaults
  /// follow the configuration.
  this(AnsConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null,
    IDeliveryChannel channel = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediateAnsUnitOfWork;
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

    this.channel = channel !is null ? channel : new SimulatedDeliveryChannel;
    dispatcher = new DeliveryDispatcher(repositories, this.clock, audit, this.channel, p);
    ports.conditions = wire!ManageConditionsUseCase();
    ports.actions = wire!ManageActionsUseCase(dispatcher);
    ports.subscriptions = wire!ManageSubscriptionsUseCase();
    ports.events = wire!ManageEventsUseCase(dispatcher);
    ports.deliveries = wire!ManageDeliveriesUseCase(dispatcher);
    ports.housekeeping = wire!HousekeepingUseCase(dispatcher);
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    ports.roles = wire!ManageRolesUseCase();
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new AnsStatisticsService(repositories, this.clock);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (CLI and GUI are trusted local adapters)
    engine = alertNotificationEngine(ports, this.clock, config.maxPageSize);
  }

  /// Built-in roles of a tenant (idempotent).
  void bootstrapTenant(string tenant) {
    ports.roles.ensureBuiltInRoles(TenantId(tenant));
  }
}
