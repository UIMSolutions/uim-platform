# UML — Agentry Service

## Component diagram

```mermaid
flowchart LR
  subgraph Clients
    Fiori[SAP Fiori 3 / UI5 app]
    Browser[Browser · tabler.io + htmx]
    CLI[uim-agentry-cli]
    GUI[uim-agentry-gui · GtkD]
    Ext[REST clients]
  end
  AR[approuter · XSUAA · optional]
  BTP[SaaS registry]
  Fiori --> AR
  AR --> Gate
  Fiori -->|/auth/login · session token| Gate
  Browser -->|/ui · session cookie| Web
  Ext --> Gate
  BTP -->|/callback| Gate

  subgraph Backend[backend · vibe.d]
    Gate[infrastructure/security · SecurityGate]
    OData[presentation/odata]
    REST[presentation/http · rest]
    Web[presentation/web · Diet views]
    Mon[infrastructure/monitoring · RequestMetrics + RecentLog]
    CLIA[presentation/cli]
    GUIA[presentation/gtk]
    Ports((AgentryPorts))
    UC[application/usecases + statistics]
    Dom[domain · validator · lifecycle]
    Repo[persistence/repositories]
    Store[(JSON snapshots · dataDir)]
    Probe[infrastructure/clients · HttpBackendProbe]
    Pub[CompositeEventPublisher · log + NotificationCenter]
    Push[infrastructure/clients · HttpPushGateway]
    WD[infrastructure/workers · SyncWatchdog]
  end
  CLI --> CLIA
  GUI --> GUIA
  Gate --> OData & REST
  Web -->|authenticate| Gate
  Web & REST --> Mon
  UC --> Files[(file storage · fileDir)]
  Web & OData & REST & CLIA & GUIA --> Ports --> UC --> Dom
  UC --> Repo --> Store
  UC --> Probe --> SAP[(SAP backend)]
  UC --> Pub
  UC --> Push --> PN[(push service)]
  WD --> Ports
```

## Class diagram — domain and ports

```mermaid
classDiagram
  class MobileApplication { name; packageName; platform: AppPlatform; status: AppStatus; offlineCapable; pushNotificationsEnabled }
  class AppDefinition { applicationId; name; definitionFormat; definitionContent; status: DefinitionStatus; validationPassed; publishedAt }
  class AppVersion { mobileApplicationId; definitionId; versionNumber; artifactUrl; status: AppVersionStatus; isMandatoryUpdate }
  class MobileDevice { mobileApplicationId; deviceName; platform; osVersion; status: DeviceStatus; groupName; lastSeenAt }
  class SyncSession { deviceId; applicationId; connectionId; status: SyncStatus; direction; bytesSent; bytesReceived }
  class BackendConnection { name; backendType; backendUrl; authMethod; status: ConnectionStatus; lastTestedAt }
  class Deployment { appVersionId; scope_: DeploymentScope; targetGroupName; status: DeploymentStatus; devicesTotal; devicesSucceeded }

  MobileApplication "1" o-- "*" AppDefinition
  MobileApplication "1" o-- "*" AppVersion
  AppDefinition "1" o-- "*" AppVersion
  MobileApplication "1" o-- "*" MobileDevice
  MobileDevice "1" o-- "*" SyncSession
  BackendConnection "1" o-- "*" SyncSession
  AppVersion "1" o-- "*" Deployment

  class MetadataObject { definitionId; type: MetadataType; moduleName; name; configuration; position }
  class DataTable { applicationId; name; kind: DataTableKind; keyField; records; revision }
  class TransmitConfiguration { applicationId; name; connectType: ConnectType; priority; pollingIntervalSeconds; timeoutSeconds }
  class ClientTransaction { deviceId; transactionName; operation; objectKey; payload; status: TransactionStatus; attempts }
  class PushMessage { applicationId; title; body; scope_: DeploymentScope; status: PushStatus; recipients; delivered }
  class StoredFile { name; folder; mimeType; sizeBytes; sha256; applicationId }
  MobileApplication "0..1" o-- "*" StoredFile
  AppDefinition "1" o-- "*" MetadataObject
  MobileApplication "1" o-- "*" DataTable
  MobileApplication "1" o-- "*" TransmitConfiguration
  MobileApplication "1" o-- "*" PushMessage
  MobileDevice "1" o-- "*" ClientTransaction

  class TenantEntry { name; plan: TenantPlan; status: TenantStatus; maxApplications; maxDevices; maxUsers }
  class UserAccount { displayName; email; language; roles; locked; mustChangePassword; passwordHash; sessionVersion }
  class Role { name; scopes; builtIn }
  class Notification { kind; priority; subject; targetType; targetId; readBy; dismissedBy }
  class AuditEntry { actor; event; subject; detail; success }
  TenantEntry "1" o-- "*" UserAccount
  TenantEntry "1" o-- "*" Role
  UserAccount "*" --> "1..*" Role

  class SecurityGate { protect(handler) }
  SecurityGate --> IAccess
  SecurityGate --> ITenantDirectory
  SecurityGate --> IAuditTrail
  AccessUseCase ..|> IAccess
  AccessUseCase --> IPasswordHasher
  AccessUseCase --> ITokenIssuer
  ManageTenantsUseCase ..|> ITenantDirectory

  class AgentryPorts {
    IManageMobileApplicationsUseCase mobileApplications
    IManageAppDefinitionsUseCase appDefinitions
    IManageAppVersionsUseCase appVersions
    IManageDevicesUseCase devices
    IManageSyncSessionsUseCase syncSessions
    IManageBackendConnectionsUseCase backendConnections
    IManageDeploymentsUseCase deployments
    IAgentryStatisticsService statistics
    IManageMetadataObjects metadataObjects
    IManageResource~DataTable~ dataTables
    IManageClientTransactions clientTransactions
    IManagePushMessages pushMessages
    IAccess access
    IManageResource~UserAccount~ users
    IManageResource~Role~ roles
    IManageTenants tenants
    INotifications notifications
    ISearch search
    IManageFiles files
  }
  class WebSessionController { login(); logout(); switchLanguage(); pageOf() }
  class WebConsoleController { list(); show(); save(); files(); rights(); toggleRight(); monitoring() }
  class EntityOperations { rowsOf(); createEntity(); updateEntity(); deleteEntity(); invokeAction() }
  WebSessionController <|-- WebConsoleController
  WebSessionController --> SecurityGate
  WebConsoleController --> EntityOperations
  EntityOperations <|-- AgentryODataController
  EntityOperations --> AgentryPorts
  ManageFilesUseCase ..|> IManageFiles
  ManageFilesUseCase --> IFileStorage
  FilesystemFileStorage ..|> IFileStorage
  MemoryFileStorage ..|> IFileStorage
  class ManageDeploymentsUseCase { createDeployment(); startDeployment(); completeDeployment(); rollbackDeployment() }
  ManageDeploymentsUseCase ..|> IManageDeploymentsUseCase
  ManageDeploymentsUseCase --> IDeploymentRepository
  ManageDeploymentsUseCase --> IAppVersionRepository
  ManageDeploymentsUseCase --> IDeviceRepository
  ManageDeploymentsUseCase --> IAgentryEventPublisher
  class ManageBackendConnectionsUseCase { testBackendConnection() }
  ManageBackendConnectionsUseCase --> IBackendProbe
  DeploymentRepository ..|> IDeploymentRepository
  DeploymentRepository --> SnapshotTenantStore
  SnapshotTenantStore --> ISnapshotStorage
  JsonFileSnapshotStorage ..|> ISnapshotStorage
```

## Sequence — release and roll out a version (OData)

```mermaid
sequenceDiagram
  actor Admin as Fiori user
  participant OD as AgentryODataController
  participant DefUC as ManageAppDefinitionsUseCase
  participant VerUC as ManageAppVersionsUseCase
  participant DepUC as ManageDeploymentsUseCase
  Admin->>OD: POST PublishAppDefinition {id}
  OD->>DefUC: publishDefinition()
  DefUC->>DefUC: validateContent() · ensureTransition(draft→published)
  Admin->>OD: POST PublishAppVersion {id}
  OD->>VerUC: publishAppVersion()
  VerUC->>VerUC: definition published? artifactUrl set?
  Admin->>OD: POST Deployments {appVersionId, scope: group}
  OD->>DepUC: createDeployment() — 422 unless version published
  Admin->>OD: POST StartDeployment {id}
  DepUC->>DepUC: resolve target devices → devicesTotal
  Admin->>OD: POST CompleteDeployment {id, devicesSucceeded}
```

## Sequence — data synchronisation

```mermaid
sequenceDiagram
  participant Dev as Device / CLI
  participant UC as ManageSyncSessionsUseCase
  participant DR as IDeviceRepository
  Dev->>UC: createSyncSession(device, app, connection)
  UC->>DR: device suspended / removed? → 422
  Dev->>UC: startSyncSession() (pending → inProgress)
  Dev->>UC: completeSyncSession(metrics)
  UC->>DR: lastSeenAt, appVersionInstalled, enrolled → active
  Note over UC: SyncWatchdogWorker fails sessions in progress longer than syncTimeoutMinutes
```

## Sequence — login and a request

```mermaid
sequenceDiagram
  actor U as User
  participant S as SessionController
  participant A as AccessUseCase
  participant G as SecurityGate
  participant C as API controller
  U->>S: POST /auth/login {tenant, username, password}
  S->>A: login()
  A->>A: verify hash · lock · tenant active? · roles
  A-->>U: session token (tenant, user, session version)
  U->>G: GET /odata/v4/agentry/Devices · Bearer token
  G->>G: verify signature and expiry
  G->>A: resume(claims) — current roles and locks
  G->>G: tenant active? · password change pending?
  G->>C: request with verified tenant, user and scopes
  C->>C: scope of the resource or action → 403
  C-->>U: data of the own tenant
  Note over G: successful changes are written to the audit log
```

## State diagrams

```mermaid
stateDiagram-v2
  direction LR
  state "Client transaction" as T {
    [*] --> queued
    queued --> applied
    queued --> failed
    queued --> discarded
    failed --> queued: retry
    failed --> discarded
    applied --> [*]
    discarded --> [*]
  }
```

```mermaid
stateDiagram-v2
  direction LR
  state "App definition" as D {
    [*] --> draft
    draft --> published: publish (valid metadata)
    draft --> archived
    published --> archived
    archived --> draft
  }
```

```mermaid
stateDiagram-v2
  direction LR
  state "App version" as V {
    [*] --> pending
    pending --> published
    pending --> withdrawn
    published --> deprecated
    deprecated --> published
    published --> withdrawn
    deprecated --> withdrawn
    withdrawn --> [*]
  }
```

```mermaid
stateDiagram-v2
  direction LR
  state "Deployment" as P {
    [*] --> pending
    pending --> deploying: start
    pending --> failed
    deploying --> deployed: complete
    deploying --> failed: complete (0 succeeded)
    failed --> pending: retry
    deployed --> rolledBack
    failed --> rolledBack
    rolledBack --> [*]
  }
```

```mermaid
stateDiagram-v2
  direction LR
  state "Sync session" as S {
    [*] --> pending
    pending --> inProgress
    pending --> cancelled
    inProgress --> completed
    inProgress --> failed
    inProgress --> cancelled
    failed --> pending: retry
  }
```
