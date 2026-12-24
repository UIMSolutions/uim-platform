# UML — HTML5 Application Repository Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Presentation
    OData[ODataController<br/>HtmlRepositoryODataEngine]
    REST[HtmlRepositoryApiController<br/>/api/v1/html-repository]
    FAPI[FilesApiController<br/>uploads, ZIP, downloads]
    CNT[ContentController<br/>/content, /serve]
    Auth[AuthController /auth]
    Web[FrontendController /app]
    UI[WebController /ui<br/>Diet views, tabler.io, htmx]
    CLI[CLI commands]
  end
  subgraph Application
    UC[ManageAppHostsUseCase, ManageAppsUseCase,<br/>ManageVersionsUseCase, ManageRoutesUseCase,<br/>DeploymentHistoryUseCase]
    FUC[ManageAppFilesUseCase]
    DEL[ContentDeliveryUseCase]
    ACC[AccessUseCase, ManageRolesUseCase,<br/>ManageTenantsUseCase, AuditLogUseCase, HousekeepingUseCase]
    SVC[NotificationService, SearchService,<br/>HtmlRepositoryStatisticsService]
  end
  subgraph Domain
    VAL[Value types<br/>app name, version code, file and route paths]
    RULES[Version state machine, deploy blockers,<br/>route resolution, content path, caching]
    ENT[Entities, quotas, roles,<br/>messages en/de]
  end
  subgraph Driven[Driven ports]
    REPO[Repositories, unit of work]
    FCS[IFileContentStore]
    CC[IContentCache]
    SEC[IPasswordHasher, ITokenIssuer, IAuditTrail, IClock]
  end
  subgraph Adapters
    DOC[DocumentRepository + mappers]
    STORE[(memory / JSON / SQLite / MongoDB)]
    FILES[(Memory / Filesystem / MongoDB<br/>FileContentStore)]
    LRU[MemoryContentCache<br/>LRU per tenant]
    CRY[Pbkdf2PasswordHasher, Hs256TokenIssuer, LoggingAuditTrail]
  end
  WRK[HousekeepingWorker]
  REST --> OData
  OData & CLI --> UC & FUC & ACC & SVC
  FAPI --> FUC
  CNT --> DEL
  Auth --> ACC
  UI --> UC & FUC & ACC & SVC & DEL
  WRK --> ACC
  UC & FUC & DEL --> VAL & RULES & ENT
  UC & FUC & DEL & ACC & SVC --> REPO
  FUC & DEL --> FCS
  UC & DEL --> CC
  ACC --> SEC
  REPO --> DOC --> STORE
  FCS --> FILES
  CC --> LRU
  SEC --> CRY
```

## Class diagram — domain

```mermaid
classDiagram
  class TenantEntry {
    TenantEntryId id
    string name
    string plan
    TenantStatus status
    long maxAppHosts
    long maxApps
    long maxUsers
  }
  class AppHost {
    AppHostId id
    string name
    AppHostPlan plan
    long sizeLimitMb
    AppHostStatus status
    string statusMessage
    isActive() bool
    ownsApps() bool
    sizeLimitBytes() long
  }
  class HtmlApp {
    HtmlAppId id
    AppHostId appHostId
    string name
    string title
    string cloudService
    AppVisibility visibility
    AppStatus status
    AppVersionId activeVersionId
    string activeVersionCode
    long deployedAt
    isDeployed() bool
    isPublic() bool
  }
  class AppVersion {
    AppVersionId id
    HtmlAppId appId
    string versionCode
    string entryPoint
    VersionStatus status
    long fileCount
    long totalBytes
    isEditable() bool
    isActive() bool
  }
  class AppFile {
    AppFileId id
    AppVersionId versionId
    string path
    string contentType
    long size
    string sha256
    etag() string
  }
  class AppRoute {
    AppRouteId id
    string source
    HtmlAppId appId
    string target
    RouteAuthentication authenticationType
    string cacheControl
    int priority
    bool enabled
    matches(path) bool
    targetPathOf(path) string
  }
  class Deployment {
    DeploymentId id
    HtmlAppId appId
    DeploymentOperation operation
    DeploymentStatus status
    string versionCode
    string previousVersionCode
    string message
  }
  class UserAccount {
    string[] roles
    string language
    bool locked
  }
  class Role {
    string[] scopes
    bool builtIn
  }
  TenantEntry "1" --> "*" AppHost : tenantId
  AppHost "1" --> "*" HtmlApp
  HtmlApp "1" --> "*" AppVersion
  AppVersion "1" --> "*" AppFile
  HtmlApp "1" --> "*" AppRoute
  HtmlApp "1" --> "*" Deployment
  HtmlApp --> AppVersion : activeVersionId
  UserAccount "*" --> "*" Role
```

## State diagrams

### Version

```mermaid
stateDiagram-v2
  [*] --> draft : create / copy
  draft --> active : deploy
  draft --> archived : archive
  active --> deprecated : another deploy / undeploy
  deprecated --> active : deploy (rollback)
  deprecated --> archived : archive
  archived --> [*] : housekeeping after versionRetentionDays
```

### Application

```mermaid
stateDiagram-v2
  [*] --> draft : create
  draft --> deployed : deploy
  deployed --> deployed : deploy / rollback
  deployed --> undeployed : undeploy
  undeployed --> deployed : deploy
  draft --> [*] : delete
  undeployed --> [*] : delete
```

## Sequence — upload and deploy

```mermaid
sequenceDiagram
  actor DEV as Developer / CI
  participant F as FilesApiController
  participant FU as ManageAppFilesUseCase
  participant A as ManageAppsUseCase
  participant R as Repositories
  participant S as IFileContentStore
  DEV->>F: POST /versions/{id}/archive (dist.zip)
  F->>FU: uploadArchive
  FU->>R: version is a draft, host size limit
  FU->>FU: expand ZIP, strip dist/, skip folders
  FU->>S: write the bytes per file
  FU->>R: AppFile records, version facts (unit of work)
  FU-->>DEV: {files, bytes, strippedRoot}
  DEV->>A: POST /apps/{id}/deploy {versionId}
  A->>R: deploy blockers (host, files, entry point, size)
  alt blocked
    A->>R: Deployment(status failed, reason)
    A-->>DEV: 422 with the reason
  else ok
    A->>R: previous → deprecated, new → active,<br/>app.activeVersion, Deployment(succeeded)
    A-->>DEV: Deployment
  end
```

## Sequence — content request

```mermaid
sequenceDiagram
  participant B as Browser
  participant C as ContentController
  participant D as ContentDeliveryUseCase
  participant K as IContentCache
  participant R as Repositories
  participant S as IFileContentStore
  B->>C: GET /serve/orders/js/app.js (If-None-Match)
  C->>D: byRoute(path, caller, authenticated)
  D->>R: routes → longest source → application
  D->>D: public / anonymous route, else token with Read
  D->>R: deployed? host active? active version
  D->>K: get(tenant, version, path)
  alt miss
    D->>R: file by path (or the entry point for paths without an extension)
    D->>S: read bytes
    D->>K: put
  end
  D-->>C: content, ETag, Cache-Control
  C-->>B: 200, or 304 when the ETag matches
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
  App --> Overview[Overview: key figures, quotas,<br/>recent deployments, draft versions]
  App --> Apps[Applications]
  Apps --> Detail[Application: versions, files,<br/>deployments, routes, details]
  App --> Hosts[App hosts]
  App --> Routes[Routes, route tester, content cache]
  App --> Deployments[Deployment history]
  App --> Admin[Administration: users, roles, tenants, audit log]
  Base[BaseController: dialogs, actions,<br/>deploy / undeploy / copy / archive / upload, navigation]
  Overview & Apps & Detail & Hosts & Routes & Deployments & Admin -.-> Base
```

## Web interface (tabler.io)

```mermaid
flowchart LR
  subgraph Page[layout.dt]
    L[Left sidebar<br/>dashboard, hosts, apps, file storage, routes,<br/>deployments, administration]
    M[Header: toggles, title, EN/DE, sign-out<br/>content block, toasts]
    R[Right sidebar<br/>#aside-detail · account · language ·<br/>rights · notifications]
  end
  M -- htmx GET /ui/apps/id --> D[_app_detail.dt<br/>versions, deploy, upload, files, history]
  D --> R
  M -- htmx GET /ui/files/id --> F[_file_detail.dt<br/>facts, preview, move, replace]
  F --> R
  M -- htmx POST right toggle --> Row[_role_row.dt]
  M -- form POST + CSRF --> PRG[redirect + flash]
  WebPage[WebPage view model<br/>texts en/de, can(scope), csrf] -.-> Page
```

## Class diagram — files and content

```mermaid
classDiagram
  class IManageAppFiles {
    <<port>>
    upload(UploadFileRequest) AppFile
    uploadArchive(UploadArchiveRequest) ArchiveResult
    update(UpdateFileRequest) AppFile
    list(TenantId, Caller, versionId) AppFile[]
    download(TenantId, AppFileId, Caller) FileDownload
    remove(TenantId, AppFileId, Caller)
    usage(TenantId, Caller) FileUsage
  }
  class IDeliverContent {
    <<port>>
    byApp(ContentRequest, appName) ContentResponse
    byRoute(ContentRequest) ContentResponse
    cacheStats(TenantId, Caller) ContentCacheStats
    purgeCache(TenantId, Caller) PurgeResult
  }
  class IFileContentStore {
    <<port>>
    write(TenantId, key, bytes)
    read(TenantId, key) bytes
    remove(TenantId, key) bool
    purgeTenant(TenantId) size_t
  }
  class IContentCache {
    <<port>>
    get(TenantId, AppVersionId, path) CachedContent
    put(TenantId, AppVersionId, CachedContent)
    purgeTenant(TenantId) size_t
    stats(TenantId) ContentCacheStats
  }
  IManageAppFiles <|.. ManageAppFilesUseCase
  IDeliverContent <|.. ContentDeliveryUseCase
  ManageAppFilesUseCase --> IAppFileRepository
  ManageAppFilesUseCase --> IFileContentStore
  ContentDeliveryUseCase --> IFileContentStore
  ContentDeliveryUseCase --> IContentCache
  IFileContentStore <|.. MemoryFileContentStore
  IFileContentStore <|.. FilesystemFileContentStore
  IFileContentStore <|.. MongoFileContentStore
  IContentCache <|.. MemoryContentCache
  IContentCache <|.. NullContentCache
```
