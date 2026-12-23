# UML — Build Apps Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Presentation
    OData[ODataController<br/>BuildAppsODataEngine]
    REST[BuildAppsApiController<br/>/api/v1/build-apps]
    Auth[AuthController /auth]
    Web[FrontendController /app]
    CLI[CLI commands]
  end
  subgraph Application
    UC[ManageApplications, Pages, Components,<br/>Entities, Connections, Flows, Members]
    BLD[BuildUseCase]
    ACC[AccessUseCase, ManageRoles,<br/>ManageTenants, AuditLog, Housekeeping]
    SVC[NotificationService, SearchService,<br/>BuildAppsStatisticsService]
  end
  subgraph Domain
    CHK[Application checker]
    BUN[Bundler]
    ENT[Entities, quotas, roles,<br/>messages en/de]
  end
  subgraph Driven[Driven ports]
    REPO[Repositories, unit of work]
    SEC[ISecretCipher, IPasswordHasher, ITokenIssuer]
  end
  subgraph Adapters
    DOC[DocumentRepository + mappers]
    STORE[(memory / JSON / SQLite / MongoDB)]
    CRY[HmacSecretCipher, Pbkdf2PasswordHasher, Hs256TokenIssuer]
  end
  WRK[HousekeepingWorker]
  REST --> OData
  OData & CLI --> UC & BLD & ACC & SVC
  Auth --> ACC
  WRK --> ACC
  UC & BLD & ACC --> ENT
  BLD --> CHK & BUN
  UC & BLD & ACC & SVC --> REPO
  UC & ACC --> SEC
  REPO --> DOC --> STORE
  SEC --> CRY
```

## Class diagram — domain

```mermaid
classDiagram
  class Application {
    string name
    AppType appType
    AppStatus status
    string version
    BuildState buildState
    UserId owner
    recordBuild(build)
    validate()
  }
  class Page {
    PageType pageType
    string route
    string componentTree
    int sortOrder
    bool isStartPage
  }
  class UIComponent {
    ComponentCategory category
    ComponentStatus status
    string properties
  }
  class DataEntity {
    EntityStatus status
    string fields
    string primaryKey
  }
  class DataConnection {
    ConnectionType connectionType
    AuthMethod authMethod
    string baseUrl
    string destinationName
    string credentials
    isComplete() bool
  }
  class LogicFlow {
    FlowTrigger trigger
    string nodes
    string connections
  }
  class ProjectMember {
    UserId userId
    ProjectRole role
    MemberStatus status
  }
  class AppBuild {
    BuildTarget buildTarget
    BuildStatus buildStatus
    DeployStatus deployStatus
    Finding[] findings
    string artifact
  }
  class Finding {
    FindingSeverity severity
    string code
    string objectType
    string objectId
  }
  class TenantEntry {
    TenantPlan plan
    TenantStatus status
    quota() TenantQuota
  }
  Application "1" --> "*" Page
  Application "1" --> "*" DataEntity
  Application "1" --> "*" DataConnection
  Application "1" --> "*" LogicFlow
  Application "1" --> "1..*" ProjectMember
  Application "1" --> "*" AppBuild
  Page "*" ..> "*" UIComponent : component tree
  LogicFlow "*" --> "0..1" Page
  AppBuild "1" *-- "*" Finding
  TenantEntry "1" --> "*" Application : tenantId
```

## State diagrams

### Application status

```mermaid
stateDiagram-v2
  [*] --> draft
  draft --> active
  active --> draft
  draft --> published : deploy a build
  active --> published : deploy a build
  published --> active : withdraw the last released build
  draft --> archived
  active --> archived
  published --> archived
  archived --> draft : activate
```

### Build state of an application

```mermaid
stateDiagram-v2
  [*] --> notBuilt
  notBuilt --> succeeded : build without errors
  notBuilt --> failed : build with errors
  succeeded --> notBuilt : content changed
  failed --> notBuilt : content changed
```

## Sequence — build and deploy

```mermaid
sequenceDiagram
  actor D as Developer
  participant UI as Fiori UI
  participant API as OData engine
  participant B as BuildUseCase
  participant C as Checker / bundler
  participant R as Repositories
  D->>UI: New build (target)
  UI->>API: StartBuild
  API->>B: start(request)
  B->>B: scope Build, project role, target, daily quota
  B->>R: application and content
  B->>C: check
  alt no errors
    B->>C: bundle
  end
  B->>R: save build and build state
  B-->>UI: build with findings
  D->>UI: Deploy
  UI->>API: DeployBuild
  API->>B: deploy(id, address)
  B->>R: release this build, application published
  B-->>UI: released build
```

## Sequence — request of a tenant user

```mermaid
sequenceDiagram
  participant UI as Browser
  participant G as Tenant guard
  participant API as OData engine
  participant U as Use case
  participant R as Repository
  UI->>G: request with token
  G->>G: verify the token, tenant from the token
  alt tenant suspended
    G-->>UI: 403
  else active
    G->>API: caller (user, scopes, tenant)
    API->>U: command
    U->>U: scope and project role
    U->>R: read and write in the tenant
    U-->>UI: result in the caller's language
  end
```
