/****************************************************************************************************************
* Copyright: (c) 2018-2026 Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
* License: Subject to the terms of the Apache 2.0 license, as written in the included LICENSE.txt file.
* Authors: Ozan Nurettin Suel (aka UI-Manufaktur UG *R.I.P*)
*****************************************************************************************************************/
module uim.platform.agentry.infrastructure.container;

import uim.platform.agentry;

mixin(ShowModule!());

@safe:

/// Dependency injection container — wires domain, application and persistence.
/// Presentation adapters (HTTP, REST, OData, CLI, GUI) are created by the entry
/// points (app.d, cli.d, gui.d) on top of this container and only see the
/// driving ports (AgentryPorts).
class Container {
  AgentryConfig config;

  // ── Driven adapters ───────────────────────────────────────────────────
  ISnapshotStorage storage; // null in "memory" mode
  MobileApplicationRepository mobileApplicationRepo;
  AppDefinitionRepository appDefinitionRepo;
  AppVersionRepository appVersionRepo;
  DeviceRepository deviceRepo;
  SyncSessionRepository syncSessionRepo;
  BackendConnectionRepository backendConnectionRepo;
  DeploymentRepository deploymentRepo;
  EntityRepository!MetadataObject metadataObjectRepo;
  EntityRepository!DataTable dataTableRepo;
  EntityRepository!TransmitConfiguration transmitConfigurationRepo;
  EntityRepository!ClientTransaction clientTransactionRepo;
  EntityRepository!PushMessage pushMessageRepo;
  EntityRepository!UserAccount userRepo;
  EntityRepository!Role roleRepo;
  EntityRepository!TenantEntry tenantRepo;
  EntityRepository!Notification notificationRepo;
  EntityRepository!AuditEntry auditRepo;
  EntityRepository!StoredFile fileRepo;
  IFileStorage fileStorage;
  CompositeEventPublisher publisher;
  IPushGateway pushGateway;
  SessionTokens tokens;
  IBackendProbe backendProbe;

  // ── Driving ports ─────────────────────────────────────────────────────
  IManageMobileApplicationsUseCase manageMobileApplications;
  IManageAppDefinitionsUseCase manageAppDefinitions;
  IManageAppVersionsUseCase manageAppVersions;
  IManageDevicesUseCase manageDevices;
  IManageSyncSessionsUseCase manageSyncSessions;
  IManageBackendConnectionsUseCase manageBackendConnections;
  IManageDeploymentsUseCase manageDeployments;
  IAgentryStatisticsService statistics;
  IManageMetadataObjects manageMetadataObjects;
  IManageResource!DataTable manageDataTables;
  IManageResource!TransmitConfiguration manageTransmitConfigurations;
  IManageClientTransactions manageClientTransactions;
  IManagePushMessages managePushMessages;
  IManageFiles manageFiles;
  IClientConfigurationService clientConfiguration;
  IAccess access;
  IManageResource!UserAccount manageUsers;
  IManageResource!Role manageRoles;
  IManageTenants manageTenants;
  IManageResource!AuditEntry auditLog;
  IAuditTrail audit;
  INotifications notifications;
  ISearch search;

  this(AgentryConfig config) {
    this.config = config;
    wirePersistence();
    wireGateways();
    wireApplication();
  }

  /// The driving ports for presentation adapters.
  AgentryPorts ports() {
    AgentryPorts p;
    p.mobileApplications = manageMobileApplications;
    p.appDefinitions = manageAppDefinitions;
    p.appVersions = manageAppVersions;
    p.devices = manageDevices;
    p.syncSessions = manageSyncSessions;
    p.backendConnections = manageBackendConnections;
    p.deployments = manageDeployments;
    p.statistics = statistics;
    p.metadataObjects = manageMetadataObjects;
    p.dataTables = manageDataTables;
    p.transmitConfigurations = manageTransmitConfigurations;
    p.clientTransactions = manageClientTransactions;
    p.pushMessages = managePushMessages;
    p.files = manageFiles;
    p.clientConfiguration = clientConfiguration;
    p.access = access;
    p.users = manageUsers;
    p.roles = manageRoles;
    p.tenants = manageTenants;
    p.auditLog = auditLog;
    p.audit = audit;
    p.notifications = notifications;
    p.search = search;
    return p;
  }

  /// The security gate of the HTTP server.
  SecurityGate gate() {
    return new SecurityGate(config, tokens, access, manageTenants, audit);
  }

  /// Built-in roles for all tenants and the first administrator of the
  /// provider tenant. Returns the generated password ("" = nothing to tell).
  string bootstrap() {
    if (config.authMode != "jwt")
      return "";
    auto password = access.bootstrapTenant(TenantId(config.provider), config.adminUser, config.adminPassword, "",
      config.adminPassword.length == 0);
    return config.adminPassword.length ? "" : password;
  }

  protected void wirePersistence() {
    if (config.usesFileStorage)
      storage = new JsonFileSnapshotStorage(config.dataDir);

    // memory: the repository's own volatile store; file: snapshots
    TRepository make(TRepository, E)(AgentryCollections collection) {
      return storage is null ? new TRepository()
        : new TRepository(new SnapshotTenantStore!(E, typeof(E.init.id), EntityMapper!E)(storage, collection));
    }

    mobileApplicationRepo = make!(MobileApplicationRepository, MobileApplication)(AgentryCollections.mobileApplications);
    appDefinitionRepo = make!(AppDefinitionRepository, AppDefinition)(AgentryCollections.appDefinitions);
    appVersionRepo = make!(AppVersionRepository, AppVersion)(AgentryCollections.appVersions);
    deviceRepo = make!(DeviceRepository, MobileDevice)(AgentryCollections.devices);
    syncSessionRepo = make!(SyncSessionRepository, SyncSession)(AgentryCollections.syncSessions);
    backendConnectionRepo = make!(BackendConnectionRepository, BackendConnection)(AgentryCollections.backendConnections);
    deploymentRepo = make!(DeploymentRepository, Deployment)(AgentryCollections.deployments);
    metadataObjectRepo = make!(EntityRepository!MetadataObject, MetadataObject)(AgentryCollections.metadataObjects);
    dataTableRepo = make!(EntityRepository!DataTable, DataTable)(AgentryCollections.dataTables);
    transmitConfigurationRepo = make!(EntityRepository!TransmitConfiguration, TransmitConfiguration)(
      AgentryCollections.transmitConfigurations);
    clientTransactionRepo = make!(EntityRepository!ClientTransaction, ClientTransaction)(
      AgentryCollections.clientTransactions);
    pushMessageRepo = make!(EntityRepository!PushMessage, PushMessage)(AgentryCollections.pushMessages);
    userRepo = make!(EntityRepository!UserAccount, UserAccount)(AgentryCollections.users);
    roleRepo = make!(EntityRepository!Role, Role)(AgentryCollections.roles);
    tenantRepo = make!(EntityRepository!TenantEntry, TenantEntry)(AgentryCollections.tenants);
    notificationRepo = make!(EntityRepository!Notification, Notification)(AgentryCollections.notifications);
    auditRepo = make!(EntityRepository!AuditEntry, AuditEntry)(AgentryCollections.auditLog);
    fileRepo = make!(EntityRepository!StoredFile, StoredFile)(AgentryCollections.files);
    fileStorage = config.usesFileStorage ? cast(IFileStorage) new FilesystemFileStorage(config.fileStorageDir)
      : cast(IFileStorage) new MemoryFileStorage;
  }

  /// Offboarding: delete every record of a tenant.
  protected void purgeTenant(TenantId tenantId) {
    void purge(TRepository)(TRepository repo) {
      auto entities = repo.findByTenant(tenantId);
      if (entities.length)
        repo.remove(entities);
    }

    purge(mobileApplicationRepo);
    purge(appDefinitionRepo);
    purge(appVersionRepo);
    purge(deviceRepo);
    purge(syncSessionRepo);
    purge(backendConnectionRepo);
    purge(deploymentRepo);
    purge(metadataObjectRepo);
    purge(dataTableRepo);
    purge(transmitConfigurationRepo);
    purge(clientTransactionRepo);
    purge(pushMessageRepo);
    purge(userRepo);
    purge(roleRepo);
    purge(notificationRepo);
    purge(auditRepo);
    purge(fileRepo);
    fileStorage.removeTenant(tenantId);
  }

  /// Name of an object shown in notifications, by navigation target.
  protected string nameOf(TenantId t, string type, string id) {
    switch (type) {
    case "syncs":
      auto s = syncSessionRepo.findById(t, SyncSessionId(id));
      return s.isNull ? "" : nameOf(t, "devices", s.deviceId.value);
    case "devices":
      return deviceRepo.findById(t, DeviceId(id)).deviceName;
    case "connections":
      return backendConnectionRepo.findById(t, BackendConnectionId(id)).name;
    case "transactions":
      return clientTransactionRepo.findById(t, ClientTransactionId(id)).transactionName;
    case "pushMessages":
      return pushMessageRepo.findById(t, PushMessageId(id)).title;
    case "definitions":
      return appDefinitionRepo.findById(t, AppDefinitionId(id)).name;
    case "versions":
      return versionName(t, AppVersionId(id));
    case "deployments":
      return versionName(t, deploymentRepo.findById(t, DeploymentId(id)).appVersionId);
    default:
      return "";
    }
  }

  protected string versionName(TenantId t, AppVersionId id) {
    auto v = appVersionRepo.findById(t, id);
    return v.isNull ? "" : (mobileApplicationRepo.findById(t, v.mobileApplicationId).name ~ " " ~ v.versionNumber).strip;
  }

  protected void wireGateways() {
    auto center = new NotificationCenter(notificationRepo, &nameOf);
    notifications = center;
    publisher = new CompositeEventPublisher(new LogEventPublisher(), center);
    pushGateway = new HttpPushGateway(config.pushGatewayUrl, config.pushGatewayToken);
    audit = new AuditTrail(auditRepo);
    tokens = new SessionTokens(config.jwtSecret.length ? config.jwtSecret : randomToken(32), config.tokenTtlMinutes * 60L);
    backendProbe = config.probeTimeoutSeconds > 0
      ? cast(IBackendProbe) new HttpBackendProbe(config.probeTimeoutSeconds)
      : cast(IBackendProbe) new DisabledBackendProbe();
  }

  protected void wireApplication() {
    auto tenants = new ManageTenantsUseCase(tenantRepo, TenantId(config.provider), publisher, &purgeTenant,
      config.minPasswordLength, config.authMode != "xsuaa");
    auto hasher = new Pbkdf2PasswordHasher(config.passwordIterations);
    AccessPolicy policy = {config.maxFailedLogins, config.lockMinutes, config.minPasswordLength};
    access = new AccessUseCase(userRepo, roleRepo, tenants, hasher, tokens, audit, publisher, policy);
    tenants.accessPort = access;
    manageTenants = tenants;
    manageUsers = new ManageUsersUseCase(userRepo, roleRepo, hasher, tenants, publisher, config.minPasswordLength);
    manageRoles = new ManageRolesUseCase(roleRepo, userRepo);
    auditLog = new AuditLogUseCase(auditRepo);

    manageMobileApplications = new ManageMobileApplicationsUseCase(mobileApplicationRepo, publisher, tenants);
    manageAppDefinitions = new ManageAppDefinitionsUseCase(appDefinitionRepo, mobileApplicationRepo, publisher);
    manageAppVersions = new ManageAppVersionsUseCase(appVersionRepo, appDefinitionRepo, publisher);
    manageDevices = new ManageDevicesUseCase(deviceRepo, mobileApplicationRepo, publisher, tenants);
    manageSyncSessions = new ManageSyncSessionsUseCase(syncSessionRepo, deviceRepo, publisher);
    manageBackendConnections = new ManageBackendConnectionsUseCase(backendConnectionRepo, backendProbe, publisher);
    manageDeployments = new ManageDeploymentsUseCase(deploymentRepo, appVersionRepo, deviceRepo, publisher);
    statistics = new AgentryStatisticsService(mobileApplicationRepo, appDefinitionRepo, appVersionRepo,
      deviceRepo, syncSessionRepo, backendConnectionRepo, deploymentRepo, clientTransactionRepo);

    manageMetadataObjects = new ManageMetadataObjectsUseCase(metadataObjectRepo, manageAppDefinitions);
    manageDataTables = new ManageDataTablesUseCase(dataTableRepo, mobileApplicationRepo);
    manageTransmitConfigurations = new ManageTransmitConfigurationsUseCase(transmitConfigurationRepo, mobileApplicationRepo);
    manageClientTransactions = new ManageClientTransactionsUseCase(clientTransactionRepo, deviceRepo, publisher);
    managePushMessages = new ManagePushMessagesUseCase(pushMessageRepo, mobileApplicationRepo, deviceRepo, pushGateway,
      publisher);
    manageFiles = new ManageFilesUseCase(fileRepo, fileStorage, mobileApplicationRepo, config.maxFileMb * 1024L * 1024,
      config.maxStorageMb * 1024L * 1024);
    clientConfiguration = new ClientConfigurationService(deviceRepo, appVersionRepo, deploymentRepo,
      transmitConfigurationRepo, dataTableRepo);
    search = wireSearch();
  }

  protected ISearch wireSearch() {
    auto s = new SearchService;
    s.add!MobileApplication("apps", "MobileApplications", t => mobileApplicationRepo.findByTenant(t),
      e => e.name, e => e.packageName ~ " " ~ e.description);
    s.add!AppDefinition("definitions", "AppDefinitions", t => appDefinitionRepo.findByTenant(t),
      e => e.name, e => e.description);
    s.add!AppVersion("versions", "AppVersions", t => appVersionRepo.findByTenant(t),
      e => e.versionNumber, e => e.releaseNotes);
    s.add!MobileDevice("devices", "Devices", t => deviceRepo.findByTenant(t),
      e => e.deviceName, e => [e.deviceModel, e.userEmail, e.groupName].filter!(x => x.length > 0).join(" · "));
    s.add!BackendConnection("connections", "BackendConnections", t => backendConnectionRepo.findByTenant(t),
      e => e.name, e => e.backendUrl);
    s.add!MetadataObject("metadata", "MetadataObjects", t => metadataObjectRepo.findByTenant(t),
      e => e.name, e => (enumValue(e.type) ~ " " ~ e.moduleName ~ " " ~ e.displayName).strip);
    s.add!DataTable("dataTables", "DataTables", t => dataTableRepo.findByTenant(t), e => e.name, e => e.description);
    s.add!TransmitConfiguration("transmitConfigurations", "TransmitConfigurations",
      t => transmitConfigurationRepo.findByTenant(t), e => e.name, e => e.description);
    s.add!ClientTransaction("transactions", "ClientTransactions", t => clientTransactionRepo.findByTenant(t),
      e => e.transactionName, e => (e.objectType ~ " " ~ e.objectKey).strip);
    s.add!PushMessage("pushMessages", "PushMessages", t => pushMessageRepo.findByTenant(t), e => e.title, e => e.body_);
    s.add!StoredFile("files", "Files", t => fileRepo.findByTenant(t), e => e.name,
      e => (e.folder ~ " " ~ e.description).strip);
    s.add!UserAccount("users", "Users", t => userRepo.findByTenant(t), e => e.displayName, e => e.email);
    s.add!Role("roles", "Roles", t => roleRepo.findByTenant(t), e => e.name, e => e.description);
    s.add!TenantEntry("tenants", "Tenants", t => manageTenants.list(t), e => e.name, e => e.contactEmail);
    return s;
  }
}

/// Build the full dependency graph.
Container buildContainer(AgentryConfig config) {
  return new Container(config);
}

///
unittest {
  mixin(ShowTest!("Container"));

  AgentryConfig cfg;
  cfg.storage = "memory";
  auto c = buildContainer(cfg);
  assert(c.storage is null);

  MobileApplicationDTO dto;
  dto.tenantId = TenantId("t1");
  dto.name = "Inventory";
  dto.packageName = "com.example.inventory";
  assert(c.ports.mobileApplications.createMobileApplication(dto).isSuccess);
  assert(c.ports.statistics.statistics(TenantId("t1")).mobileApplications == 1);
}
