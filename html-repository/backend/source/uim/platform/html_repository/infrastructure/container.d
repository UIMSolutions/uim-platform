/****************************************************************************************************************
* Copyright: © 2018-2026 Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Süel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
/// Composition root shared by the server and the CLI.
module uim.platform.html_repository.infrastructure.container;

import uim.platform.html_repository;

mixin(ShowModule!());

@safe:

class HtmlRepositoryContainer {
  HtmlRepositoryConfig config;
  StorageSetup storage;
  IDocumentStore store;
  IHtmlRepositoryUnitOfWork unitOfWork;
  IClock clock;
  LoggingAuditTrail audit;
  HtmlRepositoryRepositories repositories;
  HtmlRepositoryPorts ports;
  HousekeepingMetrics metrics;
  IFileContentStore fileContents; /// bytes of the files of the versions
  IContentCache contentCache; /// recently served files
  ODataEngine engine; /// drives OData, REST and the CLI
  SecuritySetup security; /// authentication mode, verifier and token issuer

  /// storage and clock may be injected (tests); defaults follow the configuration.
  this(HtmlRepositoryConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null,
    IFileContentStore fileContents = null) {
    this.config = config;
    setDefaultLanguage(config.defaultLanguage);
    if (storage.store is null)
      storage = createStorage(config.storage);
    this.storage = storage;
    store = storage.store;
    unitOfWork = storage.unitOfWork !is null ? storage.unitOfWork : new ImmediateHtmlRepositoryUnitOfWork;
    this.clock = clock !is null ? clock : new SystemClock;
    metrics = new HousekeepingMetrics;

    // driven adapters
    repositories = createRepositories(store);
    this.fileContents = fileContents !is null ? fileContents
      : createFileContentStore(config.fileStore, storage.kind, config.fileDirectory, config.storage);
    contentCache = config.contentCacheBytes > 0 ? cast(IContentCache) new MemoryContentCache(config.contentCacheBytes,
      config.contentCacheEntryBytes) : cast(IContentCache) new NullContentCache;
    audit = new LoggingAuditTrail(config.persistAuditLog ? repositories.logs : null, this.clock);

    // security (token verification and issuing, password hashing)
    security = configureSecurity(config);
    auto hasher = new Pbkdf2PasswordHasher(config.passwordIterations);

    // application
    auto p = config.policy;
    T wire(T, Args...)(Args extra) {
      return new T(repositories, this.clock, audit, unitOfWork, p, extra);
    }

    auto contents = this.fileContents;
    ports.hosts = wire!ManageAppHostsUseCase(contentCache);
    ports.apps = wire!ManageAppsUseCase(contents, contentCache);
    ports.versions = wire!ManageVersionsUseCase(contents);
    ports.files = wire!ManageAppFilesUseCase(contents);
    ports.routes = wire!ManageRoutesUseCase();
    ports.deployments = wire!DeploymentHistoryUseCase();
    ports.content = wire!ContentDeliveryUseCase(contents, contentCache);
    ports.housekeeping = wire!HousekeepingUseCase(contents);
    auto access = wire!AccessUseCase(cast(IPasswordHasher) hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    auto roles = wire!ManageRolesUseCase();
    ports.roles = roles;
    auto tenants = wire!ManageTenantsUseCase(cast(IManageRoles) roles, cast(IManageUsers) access);
    tenants.fileContents = contents;
    tenants.contentCache = contentCache;
    ports.tenants = tenants;
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new HtmlRepositoryStatisticsService(repositories, this.clock, p, contentCache);
    ports.notifications = new NotificationService(repositories, this.clock, p);
    ports.search = new SearchService(repositories, p);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (the CLI is a trusted local adapter)
    engine = htmlRepositoryEngine(ports, this.clock, config.maxPageSize,
      "/" ~ config.apiPath.strip("/") ~ "/html-repository/content");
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
