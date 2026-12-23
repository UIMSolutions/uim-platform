# UML — Private Link Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Presentation
    OData[ODataController<br/>PrivateLinkODataEngine]
    REST[PrivateLinkApiController<br/>/api/v1/private-link]
    Auth[AuthController /auth]
    Web[FrontendController /app]
    UI[WebController /ui<br/>Diet views, tabler.io, htmx]
    FAPI[FilesApiController<br/>/api/v1/private-link/files]
    CLI[CLI commands]
  end
  subgraph Application
    UC[ManageInstancesUseCase, ManageEndpointsUseCase,<br/>ManageBindingsUseCase]
    ACC[AccessUseCase, ManageRolesUseCase,<br/>ManageTenantsUseCase, AuditLogUseCase, HousekeepingUseCase]
    SVC[NotificationService, SearchService,<br/>PrivateLinkStatisticsService]
    FUC[ManageFilesUseCase]
  end
  subgraph Domain
    NET[Network types<br/>private IP, host name, port, resource ID]
    SM[Endpoint state machine,<br/>derived instance state, resolution]
    ENT[Entities, quotas, roles,<br/>messages en/de]
  end
  subgraph Driven[Driven ports]
    REPO[Repositories, unit of work]
    FCS[IFileContentStore]
    SEC[IPasswordHasher, ITokenIssuer, IAuditTrail, IClock]
  end
  subgraph Adapters
    DOC[DocumentRepository + mappers]
    STORE[(memory / JSON / SQLite / MongoDB)]
    FILES[(Memory / Filesystem<br/>FileContentStore)]
    CRY[Pbkdf2PasswordHasher, Hs256TokenIssuer, LoggingAuditTrail]
  end
  WRK[HousekeepingWorker]
  REST --> OData
  OData & CLI --> UC & ACC & SVC
  Auth --> ACC
  UI --> UC & ACC & SVC & FUC
  FAPI --> FUC
  FUC --> REPO & FCS
  FCS --> FILES
  WRK --> ACC
  UC --> NET & SM & ENT
  ACC --> ENT
  UC & ACC & SVC --> REPO
  ACC --> SEC
  REPO --> DOC --> STORE
  SEC --> CRY
```

## Class diagram — domain

```mermaid
classDiagram
  class TenantEntry {
    id
    plan : free | standard | enterprise
    status : active | suspended
    maxInstances
    maxBindings
    maxUsers
  }
  class ServiceInstance {
    id
    name
    iaasProvider : azure | aws | gcp
    resourceId
    region
    plan : standard | premium
    labels[]
    status : InstanceStatus
    suspended : bool
    privateEndpointId
    isReady()
  }
  class PrivateEndpoint {
    id
    serviceInstanceId
    name
    requestMessage
    privateIpAddress
    hostname
    port
    providerEndpointId
    status : EndpointStatus
    approvedAt
    statusChangedAt
    isReady()
    hasAddress()
  }
  class ServiceBinding {
    id
    serviceInstanceId
    applicationId
    privateEndpointId
    hostname
    privateIpAddress
    port
    status : active | revoked
    revokedAt
    isActive()
    credentials() Json
  }
  class UserAccount {
    id
    displayName
    email
    language
    roles[]
    locked
  }
  class Role {
    id
    scopes[] : Read | Bind | Manage | Admin
    builtIn
  }
  class LogEntry {
    category
    severity
    eventType
    subject
    actor
  }
  TenantEntry "1" --> "*" ServiceInstance
  TenantEntry "1" --> "*" UserAccount
  ServiceInstance "1" --> "*" PrivateEndpoint
  ServiceInstance "1" --> "*" ServiceBinding
  PrivateEndpoint "1" --> "*" ServiceBinding : address of
  UserAccount "*" --> "*" Role
```

## State diagrams

### Private endpoint

```mermaid
stateDiagram-v2
  [*] --> pendingAcceptance : request
  pendingAcceptance --> approved : approve (IP, host name, port)
  pendingAcceptance --> rejected : reject
  pendingAcceptance --> failed
  approved --> ready
  approved --> disconnected
  approved --> failed
  ready --> disconnected
  ready --> failed
  disconnected --> ready
  disconnected --> failed
  rejected --> pendingAcceptance : request again
  failed --> pendingAcceptance : request again
```

### Service instance (derived from its endpoints)

```mermaid
stateDiagram-v2
  [*] --> pending : no endpoint yet
  pending --> provisioning : endpoint requested
  provisioning --> ready : an endpoint is ready
  provisioning --> failed : only rejected or failed endpoints
  ready --> provisioning : no ready endpoint, one pending, approved or disconnected
  ready --> failed : no ready endpoint, only rejected or failed ones
  failed --> provisioning : request again
  ready --> suspended : suspend (wins over every other state)
  suspended --> ready : resume (state derived again)
```

## Sequence — request, approve, bind

```mermaid
sequenceDiagram
  actor NA as Network administrator
  actor DEV as Developer
  participant API as OData engine
  participant I as ManageInstancesUseCase
  participant E as ManageEndpointsUseCase
  participant B as ManageBindingsUseCase
  participant R as Repositories
  NA->>API: POST ServiceInstances {azure, resourceId, region}
  API->>I: create (Manage, quota, resource ID format)
  I->>R: save instance (pending)
  NA->>API: POST PrivateEndpoints {serviceInstanceId}
  API->>E: create (provider and region of the instance)
  E->>R: save endpoint (pendingAcceptance), refresh instance
  NA->>API: ApproveEndpoint {id, 10.20.4.12, host, 1433}
  API->>E: approve (private address, transition)
  E->>R: endpoint approved, instance provisioning
  NA->>API: SetEndpointStatus {id, ready}
  E->>R: endpoint ready, instance ready
  DEV->>API: POST ServiceBindings {serviceInstanceId, applicationId}
  API->>B: create (Bind, ready endpoint, one per application, quota)
  B->>R: binding with host name, address and port
  API-->>DEV: binding with credentials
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
    U->>U: scope check
    U->>R: read and write in the tenant
    U-->>UI: result in the caller's language
  end
```

## Frontend structure

```mermaid
flowchart TB
  App[App view: ShellBar with search, notifications, help, user menu;<br/>side navigation]
  App --> Overview[Overview: key figures, quotas,<br/>endpoints waiting for approval]
  App --> Instances[Service instances]
  Instances --> Detail[Instance: details, endpoints, bindings]
  App --> Endpoints[Private endpoints]
  App --> Bindings[Bindings]
  App --> Admin[Administration: users, roles, tenants, audit log]
  Base[BaseController: dialogs, actions,<br/>approval workflow, navigation]
  Overview & Instances & Detail & Endpoints & Bindings & Admin -.-> Base
```

## Web interface (tabler.io)

```mermaid
flowchart LR
  subgraph Page[layout.dt]
    L[Left sidebar<br/>navigation by right<br/>collapses to icons]
    M[Header: toggles, title, EN/DE, sign-out<br/>content block, toasts]
    R[Right sidebar<br/>#aside-detail · account · language ·<br/>rights · notifications]
  end
  M -- htmx GET detail --> R
  M -- htmx POST right toggle --> Row[_role_row.dt]
  M -- form POST + CSRF --> PRG[redirect + flash]
  WebPage[WebPage view model<br/>texts en/de, can(scope), csrf] -.-> Page
```

## Class diagram — file storage

```mermaid
classDiagram
  class StoredFile {
    StoredFileId id
    TenantId tenantId
    string name
    string folder
    string contentType
    long size
    string sha256
    string[] labels
    UserId createdBy
    path() string
    isOwnedBy(UserId) bool
  }
  class IManageFiles {
    <<port>>
    upload(UploadFileRequest) StoredFile
    update(UpdateFileRequest) StoredFile
    list(TenantId, Caller, folder) StoredFile[]
    download(TenantId, StoredFileId, Caller) FileDownload
    remove(TenantId, StoredFileId, Caller)
    usage(TenantId, Caller) FileUsage
  }
  class IFileContentStore {
    <<port>>
    write(TenantId, key, bytes)
    read(TenantId, key) bytes
    remove(TenantId, key) bool
    purgeTenant(TenantId) size_t
  }
  IManageFiles <|.. ManageFilesUseCase
  ManageFilesUseCase --> IStoredFileRepository
  ManageFilesUseCase --> IFileContentStore
  IFileContentStore <|.. MemoryFileContentStore
  IFileContentStore <|.. FilesystemFileContentStore
  IStoredFileRepository <|.. StoredFileRepository
```
