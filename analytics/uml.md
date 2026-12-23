# UML — Analytics Service

Component, class and sequence diagrams of the analytics service. Source: `backend/source/uim/platform/analytics/`.

## Components (hexagonal layers)

```mermaid
flowchart LR
  subgraph Presentation
    OD[OData v4 engine<br/>odata/]
    REST[REST controllers<br/>http/]
    WEB[Web console /ui<br/>web/]
    CLI[CLI<br/>cli/]
    FIO[Fiori file server /app]
  end
  subgraph Ports
    DRV[AnalyticsPorts<br/>driving: connections, assets, files,<br/>tenants, auth, users, roles, auditLog,<br/>statistics, notifications, search, housekeeping]
    REPO[driven: IConnectionRepository,<br/>IAssetRepository, tenants, users, roles, logs]
  end
  subgraph Application
    UC[ManageConnectionsUseCase<br/>ManageAssetsUseCase<br/>tenants, users, roles, files]
    SVC[Housekeeping, Statistics,<br/>Notifications, Search, DemoData]
  end
  subgraph Domain
    ENT[DataConnection, InsightAsset,<br/>TenantEntry, User, Role, LogEntry]
    LC[lifecycle: nextAssetStatus,<br/>requirePublishable, checkConnection]
    MSG[messages en/de]
  end
  subgraph Persistence
    REP[DocumentRepository-based repositories]
    ST[(memory · JSON file · SQLite · MongoDB)]
    FS[(file storage)]
  end
  subgraph Infrastructure
    CFG[configuration] 
    SEC[security JWT/XSUAA, tenancy guard]
    WRK[housekeeping worker]
    MON[metrics, logging]
  end
  REST --> OD
  CLI --> OD
  WEB --> DRV
  OD --> DRV
  DRV --> UC
  DRV --> SVC
  UC --> ENT
  UC --> LC
  UC --> REPO
  SVC --> REPO
  REP -.implements.-> REPO
  REP --> ST
  WRK --> SVC
  SEC --> OD
```

## Domain classes

```mermaid
classDiagram
  class DataConnection {
    +ConnectionId id
    +string name
    +ConnectionType connectionType
    +ConnectionMode mode
    +ConnectionStatus status
    +AuthenticationType authentication
    +string sourceSystem
    +string url
    +string technicalUser
    +string defaultSchema
    +SysTime lastCheckedAt
    +string lastError
    +usable() bool
    +validate()
  }
  class InsightAsset {
    +AssetId id
    +string name
    +AssetKind kind
    +AssetStatus status
    +AssetVisibility visibility
    +ConnectionId connectionId
    +string folder
    +string[] dimensions
    +string[] measures
    +string[] tags
    +long version_
    +SysTime publishedAt
    +string publishedBy
    +isPublished() bool
    +visibleTo(user, admin) bool
    +needsMeasures() bool
    +validate()
  }
  class TenantEntry {
    +string id
    +TenantPlan plan
    +TenantStatus status
    +long maxConnections
    +long maxAssets
    +long maxUsers
    +quota() TenantQuota
  }
  class ConnectionType {
    <<enumeration>>
    datasphere
    hana
    s4hana
    bw
    odata
    sql
    file
  }
  class AssetKind {
    <<enumeration>>
    story
    dashboard
    model
    planning
    dataset
  }
  class AssetStatus {
    <<enumeration>>
    draft
    published
    archived
  }
  DataConnection --> ConnectionType
  InsightAsset --> AssetKind
  InsightAsset --> AssetStatus
  InsightAsset "0..*" --> "0..1" DataConnection : connectionId
  TenantEntry "1" o-- "0..*" DataConnection
  TenantEntry "1" o-- "0..*" InsightAsset
```

## Use cases and ports

```mermaid
classDiagram
  class IManageConnections {
    <<interface>>
    +create(t, input, caller)
    +update(t, id, changes, caller)
    +remove(t, id, caller)
    +check(t, id, caller, lang) ConnectionCheckResult
  }
  class IManageAssets {
    <<interface>>
    +create(t, input, caller)
    +update(t, id, changes, caller)
    +remove(t, id, caller)
    +transition(t, id, action, caller) InsightAsset
    +copy(t, id, name, caller) InsightAsset
    +countByKind(t)
  }
  class ResourceInteractor~T~ {
    +create / PATCH / get / list / remove
    scopes, audit, Changes~T~
  }
  class ContentInteractor~T~
  class ManageConnectionsUseCase
  class ManageAssetsUseCase
  class IConnectionRepository {
    <<interface>>
  }
  class IAssetRepository {
    <<interface>>
  }
  ResourceInteractor <|-- ContentInteractor
  ContentInteractor <|-- ManageConnectionsUseCase
  ContentInteractor <|-- ManageAssetsUseCase
  IManageConnections <|.. ManageConnectionsUseCase
  IManageAssets <|.. ManageAssetsUseCase
  ManageConnectionsUseCase --> IConnectionRepository
  ManageConnectionsUseCase --> IAssetRepository : connection in use
  ManageAssetsUseCase --> IAssetRepository
  ManageAssetsUseCase --> IConnectionRepository : publishable
```

## Sequence: publish an asset from the Fiori app

```mermaid
sequenceDiagram
  actor P as Publisher
  participant UI as Fiori app (Assets)
  participant AR as Approuter
  participant OD as OData engine
  participant G as Tenant guard / JWT
  participant UC as ManageAssetsUseCase
  participant D as lifecycle (domain)
  participant R as Repositories
  P->>UI: Publish (toolbar or details)
  UI->>AR: POST /odata/v4/analytics/PublishAsset {id}
  AR->>OD: forward with bearer token
  OD->>G: verify token, tenant active, scope Publish
  OD->>UC: transition(tenant, id, publish, caller)
  UC->>R: asset + its connection
  UC->>D: nextAssetStatus(draft, publish), requirePublishable
  D-->>UC: published (or an error: no usable connection, no measures)
  UC->>R: save (version + 1, publishedAt, publishedBy)
  UC->>R: audit log entry (content)
  UC-->>OD: InsightAsset
  OD-->>UI: 200 asset
  UI-->>P: toast "published", lists refreshed
```

## Sequence: housekeeping

```mermaid
sequenceDiagram
  participant W as Worker (every housekeepingIntervalSeconds)
  participant H as Housekeeping service
  participant C as ManageConnectionsUseCase
  participant L as Audit log
  loop each worker tenant
    W->>H: run(tenant)
    H->>C: recheck connections whose lastCheckedAt is older than connectionCheckSeconds
    C-->>H: checked, failed (status error + lastError)
    H->>L: purge entries older than logRetentionDays
    H-->>W: HousekeepingResult {checkedConnections, failedConnections, logEntries}
  end
```

## Frontend structure

```mermaid
flowchart TB
  C[Component.js] --> APP[App view: ShellBar, SideNavigation]
  APP --> OV[Overview]
  APP --> CO[Connections]
  APP --> AS[Assets]
  APP --> AD[Admin: users, roles, tenants, logs]
  APP --> HD[header fragments: Search, Notifications, UserMenu,<br/>Profile, Password, Settings, Help, Login]
  CO & AS -.extends.-> LC[ListController] -.extends.-> BC[BaseController]
  BC --> MD[model: models, dialogs, formatter, session, settings, notifications]
  CO --> CD[ConnectionDialog]
  AS --> ADg[AssetDialog, CopyDialog]
  BC --> DD[DetailsDialog: check, publish, unpublish, archive, restore, edit]
```
