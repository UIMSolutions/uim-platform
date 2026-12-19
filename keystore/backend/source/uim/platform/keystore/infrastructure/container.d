/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server, the CLI and the GUI.
module uim.platform.keystore.infrastructure.container;

import uim.platform.keystore;
import uim.platform.keystore.presentation.odata.engine : keystoreEngine;

mixin(ShowModule!());

@safe:

class KstContainer {
  KstConfig config;
  StorageSetup storage;
  IDocumentStore store;
  IKstUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  KstRepositories repositories;
  KstPorts ports;
  HousekeepingMetrics metrics;
  ODataEngine engine; /// drives OData, REST, CLI and GUI
  SecuritySetup security; /// authentication mode, verifier and token issuer
  ISecretCipher cipher; /// seals keystore files, passwords, key entries and stored passwords
  MasterKey secretKey; /// where the key of the cipher came from

  /// storage and clock may be injected (tests); defaults follow the
  /// configuration.
  this(KstConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediateKstUnitOfWork;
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
    ports.keystores = wire!ManageKeystoresUseCase(cipher);
    ports.entries = wire!ManageKeyEntriesUseCase(cipher);
    ports.passwords = wire!ManageKeyPasswordsUseCase(cipher);
    ports.lookup = wire!LookupUseCase(cipher);
    ports.housekeeping = wire!HousekeepingUseCase();
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    auto roles = wire!ManageRolesUseCase();
    ports.roles = roles;
    ports.tenants = wire!ManageTenantsUseCase(cast(IManageRoles) roles, cast(IManageUsers) access);
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new KstStatisticsService(repositories, this.clock, p);
    ports.notifications = new NotificationService(repositories, this.clock, p);
    ports.search = new SearchService(repositories, p);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (CLI and GUI are trusted local adapters)
    engine = keystoreEngine(ports, this.clock, config.maxPageSize, p);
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
