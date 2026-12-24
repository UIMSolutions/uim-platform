/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server and the CLI.
module uim.platform.datasphere_composer.infrastructure.container;

import uim.platform.datasphere_composer;

mixin(ShowModule!());

@safe:

class ComposerContainer {
  ComposerConfig config;
  StorageSetup storage;
  IDocumentStore store;
  IComposerUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  ComposerRepositories repositories;
  ComposerPorts ports;
  HousekeepingMetrics metrics;
  ODataEngine engine; /// drives OData, REST and the CLI
  SecuritySetup security; /// authentication mode, verifier and token issuer
  ISecretCipher cipher; /// seals secrets at rest
  MasterKey secretKey; /// where the key of the cipher came from
  IFileContentStorage fileContents; /// content of the stored files

  /// storage and clock may be injected (tests); defaults follow the configuration.
  this(ComposerConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediateComposerUnitOfWork;
    this.clock = clock !is null ? clock : new SystemClock;
    metrics = new HousekeepingMetrics;

    // driven adapters
    repositories = createRepositories(store);
    audit = new LoggingAuditTrail(config.persistAuditLog ? repositories.logs : null, this.clock);

    // security (token verification and issuing, password hashing)
    security = configureSecurity(config);
    secretKey = resolveMasterKey(config.secretKey, config.secretKeyFile, config.storage.kind != "memory");
    cipher = new HmacSecretCipher(secretKey.key);
    auto hasher = new Pbkdf2PasswordHasher(config.passwordIterations);

    // application
    auto p = config.policy;
    T wire(T, Args...)(Args extra) {
      return new T(repositories, this.clock, audit, unitOfWork, p, extra);
    }

    ports.providers = wire!ManageProvidersUseCase();
    ports.products = wire!ManageProductsUseCase();
    ports.rules = wire!ManageRulesUseCase();
    ports.configs = wire!ManageConfigsUseCase();
    ports.mappings = wire!ManageMappingsUseCase();
    ports.records = wire!ManageRecordsUseCase();
    ports.compose = wire!ComposeUseCase();
    ports.profiles = wire!ProfilesUseCase();
    ports.housekeeping = wire!HousekeepingUseCase();
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    auto roles = wire!ManageRolesUseCase();
    ports.roles = roles;
    fileContents = createFileStorage(config.files, storage.kind.length ? storage.kind : config.storage.kind);
    ports.files = wire!ManageFilesUseCase(fileContents);
    auto tenants = wire!ManageTenantsUseCase(cast(IManageRoles) roles, cast(IManageUsers) access);
    tenants.fileContents = fileContents;
    ports.tenants = tenants;
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new ComposerStatisticsService(repositories, this.clock, p);
    ports.notifications = new NotificationService(repositories, this.clock, p);
    ports.search = new SearchService(repositories, p);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (the CLI is a trusted local adapter)
    engine = composerEngine(ports, this.clock, config.maxPageSize);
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
