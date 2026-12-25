# UML — Solution Lifecycle Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Clients
    UI[Fiori app /app]
    WEB[Browser /ui]
    PIPE[Pipelines]
    CLI[CLI]
  end
  AR[Approuter + XSUAA]
  subgraph Presentation
    OD[OData v4 engine + EDM model]
    REST[REST controller]
    AUTH[Auth / health controllers]
    CMD[CLI commands]
    CON[Web console: Diet, tabler.io, htmx]
  end
  subgraph Application
    UC[Use cases: archives, solutions, tenants, users, roles, housekeeping, files]
    AS[Services: statistics, notifications, search, capabilities, demo data]
  end
  subgraph Domain
    ENT[Entities: MtaArchive, Mta, MtaOperation, MtaSubscription, TenantEntry, UserAccount, Role, LogEntry, StoredFile]
    DS[Domain services: descriptors, upgrades, quotas, roles]
    MSG[Message catalog en/de]
  end
  subgraph Ports
    DRV[Driving ports]
    DRN[Driven ports: repositories, IDeploymentGateway, IClock, IAuditTrail, IFileStorage]
  end
  subgraph Persistence
    REPO[Document repositories + mappers]
    FS[(file storage: memory / directory)]
    ST[(memory / JSON file / SQLite / MongoDB)]
  end
  subgraph Infrastructure
    SEC[Security JWT / XSUAA, tenant guard]
    GW[SimulatedDeploymentGateway]
    WRK[Operations and housekeeping workers]
  end
  UI --> AR --> OD
  UI --> OD
  WEB --> CON --> DRV
  AR --> CON
  PIPE --> REST
  CLI --> CMD
  REST --> OD
  CMD --> OD
  OD --> DRV
  AUTH --> DRV
  DRV --> UC
  UC --> AS
  UC --> ENT
  UC --> DS
  UC --> DRN
  DRN --> REPO --> ST
  DRN --> GW
  DRN --> FS
  SEC --> OD
  WRK --> UC
```

## Class diagram — domain

```mermaid
classDiagram
  class MtaArchive {
    +string mtaId
    +string mtaVersion
    +string namespace_
    +string fileName
    +long fileSizeBytes
    +string checksum
    +string descriptor
    +bool validated
    +MtaModule[] modules
    +validate()
  }
  class Mta {
    +string mtaId
    +string mtaVersion
    +SolutionType solutionType
    +string spaceId
    +MtaStatus status
    +MtaModule[] modules
    +long deployedAt
    +isRunning() bool
    +isBusy() bool
    +isOffered() bool
  }
  class MtaModule {
    +string name
    +string moduleType
    +ModuleState state
    +string[] urls
  }
  class MtaOperation {
    +OperationType operationType
    +OperationStatus status
    +int progressPercent
    +string progressMessage
    +string errorMessage
    +isActive() bool
  }
  class MtaSubscription {
    +string mtaId
    +TenantId providerTenantId
    +MtaId providerSolutionId
    +SubscriptionStatus status
    +isInUse() bool
  }
  class TenantEntry {
    +Plan plan
    +TenantStatus status
    +quota() TenantQuota
  }
  class StoredFile {
    +string name
    +string folder
    +string archiveId
    +long sizeBytes
    +string sha256
    +path() string
  }
  class IFileStorage {
    <<port>>
    +put(file, content)
    +find(tenant, id) StoredFile
    +read(tenant, id) bytes
    +remove(tenant, id) bool
  }
  class IDeploymentGateway {
    <<port>>
    +step(operation, modules) DeploymentStep
    +deployedModules(operation, modules) MtaModule[]
    +cancel(operation)
  }
  TenantEntry "1" --> "*" MtaArchive : owns
  TenantEntry "1" --> "*" Mta : owns
  MtaArchive "1" --> "*" Mta : deployed as
  MtaArchive "1" *-- "*" MtaModule
  Mta "1" *-- "*" MtaModule
  Mta "1" --> "*" MtaOperation
  MtaSubscription "1" --> "*" MtaOperation
  MtaSubscription "*" --> "1" Mta : of the provider
  IDeploymentGateway ..> MtaOperation
  StoredFile "*" --> "0..1" MtaArchive : file of
  IFileStorage ..> StoredFile
```

## State diagrams

### Operation

```mermaid
stateDiagram-v2
  [*] --> queued
  queued --> running : first step
  running --> running : step
  running --> finished
  running --> failed : error, archive or provider gone
  queued --> failed
  queued --> aborted
  running --> aborted
```

### Solution

```mermaid
stateDiagram-v2
  [*] --> deploying : deploy
  deploying --> deployed : finished
  deploying --> failed : failed / aborted
  failed --> deploying : deploy again
  deployed --> updating : update
  failed --> updating : update (a version still runs)
  updating --> deployed : finished / aborted
  updating --> failed : failed (previous version stays)
  deployed --> deleting : undeploy
  failed --> deleting : undeploy
  deleting --> [*] : finished
  deleting --> failed : failed
```

### Subscription

```mermaid
stateDiagram-v2
  [*] --> subscribing : subscribe
  subscribing --> subscribed : finished
  subscribing --> failed : failed / aborted
  failed --> subscribing : subscribe again
  subscribed --> unsubscribing : unsubscribe
  unsubscribing --> [*] : finished
  unsubscribing --> subscribed : aborted
  unsubscribing --> failed : failed
```

## Sequence — deploy

```mermaid
sequenceDiagram
  actor D as Deployer
  participant UI as Fiori app
  participant O as OData
  participant U as SolutionLifecycleUseCase
  participant W as Operations worker
  participant G as IDeploymentGateway
  D->>UI: Deploy (archive, space)
  UI->>O: DeployMta
  O->>U: deploy (scope, quota, no active operation)
  U-->>O: operation queued, solution deploying
  O-->>UI: operation
  loop every operationIntervalSeconds
    W->>U: advanceAll(tenant)
    U->>G: step(operation, modules)
    G-->>U: progress, message
  end
  U->>U: finished: version, modules, status deployed
  loop while operations are active
    UI->>O: read active operations
    O-->>UI: progress, log
  end
```

## Sequence — subscribe

```mermaid
sequenceDiagram
  participant C as Consumer tenant
  participant U as SolutionLifecycleUseCase
  participant P as Solutions of the provider tenant
  C->>U: SubscribeMta(provider, mtaId)
  U->>P: offered and running?
  P-->>U: solution
  U->>U: quota, not yet subscribed
  U-->>C: operation queued
  Note over U: the worker advances the operation
  U->>U: subscription subscribed
  Note over P: undeploy is refused while subscribed
```

## Frontend structure

```mermaid
flowchart TB
  C[Component.js + manifest.json] --> APP[App view: ShellBar search, notifications, help, user menu; SideNavigation; follows running operations]
  APP --> OV[Overview]
  APP --> SO[Solutions] --> SD[SolutionDetail: info, modules, operations]
  APP --> AR[Archives]
  APP --> OP[Operations]
  APP --> SU[Subscriptions and offers]
  APP --> AD[Admin: users, roles, tenants, audit log]
  BC[BaseController: dialogs, actions, navigation, filters] -.-> OV & SO & SD & AR & OP & SU & AD
  M[model: models, dialogs, formatter, session, settings, notifications] -.-> BC
  F[fragments: Archive, Deploy, Update, Subscribe, Operation, Login, Password, Profile, Settings, Help, User, Role, Tenant] -.-> BC
```
