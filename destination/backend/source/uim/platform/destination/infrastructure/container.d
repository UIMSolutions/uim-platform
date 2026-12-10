/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server, the CLI and the GUI.
module uim.platform.destination.infrastructure.container;

import uim.platform.destination;
import uim.platform.destination.presentation.odata.engine : destinationEngine;

mixin(ShowModule!());

@safe:

class DstContainer {
  DstConfig config;
  StorageSetup storage;
  IDocumentStore store;
  IDstUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  DstRepositories repositories;
  DstPorts ports;
  HousekeepingMetrics metrics;
  ODataEngine engine; /// drives OData, REST, CLI and GUI
  SecuritySetup security; /// authentication mode, verifier and token issuer
  ISecretCipher cipher; /// seals the secrets of destinations, fragments and certificates
  MasterKey secretKey; /// where the key of the cipher came from
  IHttpGateway http; /// connection checks and token services

  /// storage and clock may be injected (tests); defaults follow the
  /// configuration.
  this(DstConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null, IHttpGateway http = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediateDstUnitOfWork;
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

    secretKey = resolveMasterKey(config.secretKey, config.secretKeyFile, config.storage.kind != "memory");
    cipher = new HmacSecretCipher(secretKey.key);
    this.http = http !is null ? http : config.policy.allowOutbound ? cast(IHttpGateway) new VibeHttpGateway
      : new OfflineHttpGateway;
    auto tokens = new TokenBroker(this.http, this.clock, p);
    auto destinations = wire!ManageDestinationsUseCase(cipher, tokens, this.http);
    ports.destinations = destinations;
    ports.fragments = wire!ManageFragmentsUseCase(cipher, tokens);
    ports.certificates = wire!ManageCertificatesUseCase(cipher);
    ports.lookup = wire!LookupUseCase(destinations, cipher, tokens);
    ports.housekeeping = wire!HousekeepingUseCase(destinations);
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    auto roles = wire!ManageRolesUseCase();
    ports.roles = roles;
    ports.tenants = wire!ManageTenantsUseCase(cast(IManageRoles) roles, cast(IManageUsers) access);
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new DstStatisticsService(repositories, this.clock, p);
    ports.notifications = new NotificationService(repositories, this.clock, p);
    ports.search = new SearchService(repositories, p);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (CLI and GUI are trusted local adapters)
    engine = destinationEngine(ports, this.clock, config.maxPageSize, p);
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
