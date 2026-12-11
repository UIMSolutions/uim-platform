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
  ISecretCipher cipher; /// seals the client secrets of the identity providers
  MasterKey secretKey; /// where the key of the cipher came from
  ICustomerMessenger messenger; /// delivers verification and reset codes

  /// storage and clock may be injected (tests); defaults follow the
  /// configuration.
  this(CidConfig config, StorageSetup storage = StorageSetup.init, IClock clock = null,
    ICustomerMessenger messenger = null) {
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
    auto hasher = cast(IPasswordHasher) new Pbkdf2PasswordHasher(config.passwordIterations);
    auto random = cast(ISecretGenerator) new RandomSecretGenerator;
    secretKey = resolveMasterKey(config.secretKey, config.secretKeyFile, config.storage.kind != "memory");
    cipher = new HmacSecretCipher(secretKey.key);
    if (messenger is null)
      messenger = config.messenger == "memory" ? cast(ICustomerMessenger) new MemoryCustomerMessenger
        : cast(ICustomerMessenger) new LogCustomerMessenger;
    this.messenger = messenger;

    // application
    auto p = config.policy;
    T wire(T, Args...)(Args extra) {
      return new T(repositories, this.clock, audit, unitOfWork, p, extra);
    }

    auto consents = wire!ManageConsentsUseCase();
    auto policies = wire!ManagePoliciesUseCase();
    ports.flows = wire!CustomerFlowsUseCase(hasher, random, messenger, consents);
    ports.customers = wire!ManageCustomersUseCase(hasher, random, messenger);
    ports.sessions = wire!ManageSessionsUseCase();
    ports.identities = wire!ManageIdentitiesUseCase();
    ports.consents = consents;
    ports.events = wire!CustomerEventsUseCase();
    ports.statements = wire!ManageStatementsUseCase();
    ports.providers = wire!ManageProvidersUseCase(cipher);
    ports.screenSets = wire!ManageScreenSetsUseCase();
    ports.policies = policies;
    ports.accounts = wire!ManageAccountsUseCase(hasher, security.issuer, random);
    ports.housekeeping = wire!HousekeepingUseCase();
    auto access = wire!AccessUseCase(hasher, security.issuer);
    ports.authentication = access;
    ports.users = access;
    auto roles = wire!ManageRolesUseCase();
    ports.roles = roles;
    ports.tenants = wire!ManageTenantsUseCase(cast(IManageRoles) roles, cast(IManageUsers) access,
      cast(IManagePolicies) policies);
    ports.auditLog = wire!AuditLogUseCase();
    ports.statistics = new CidStatisticsService(repositories, this.clock, p);
    ports.notifications = new NotificationService(repositories, this.clock, p);
    ports.search = new SearchService(repositories, p);

    // one engine for all management adapters; the HTTP server switches on
    // scope enforcement (CLI and GUI are trusted local adapters)
    engine = customerIdentityEngine(ports, this.clock, config.maxPageSize);
  }

  /// Built-in roles and the default site policy of a tenant (idempotent).
  void bootstrapTenant(string tenant) {
    auto t = TenantId(tenant);
    ports.roles.ensureBuiltInRoles(t);
    ports.policies.ensureDefault(t);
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
