# UML — Snowflake Connect Service

## Component diagram (hexagonal layers)

```mermaid
flowchart LR
  subgraph Clients
    UI[Fiori app /app]
    INT[REST clients]
    CLI[CLI]
  end
  AR[Approuter + XSUAA]
  subgraph Presentation
    OD[OData v4 engine + EDM model]
    REST[REST controller]
    AUTH[Auth / health controllers]
    CMD[CLI commands]
  end
  subgraph Application
    UC[Use cases: accounts, connectors, warehouses, databases, shares, Snowflake roles, requests, tenants, users, roles, housekeeping]
    AS[Services: statistics, notifications, search, capabilities, demo data]
  end
  subgraph Domain
    ENT[Entities]
    DS[State machines, credits, quotas]
    MSG[Message catalog en/de]
  end
  subgraph Ports
    DRV[Driving ports IManage*]
    DRN[Driven ports: repositories, IClock, IAuditTrail, ITokenIssuer, IPasswordHasher]
  end
  subgraph Persistence
    REPO[Document repositories + mappers]
    ST[(memory / JSON file / SQLite / MongoDB)]
  end
  subgraph Infrastructure
    CFG[Configuration]
    SEC[Security JWT / XSUAA, tenant guard]
    WRK[Housekeeping worker]
  end
  UI --> AR --> OD
  UI --> OD
  INT --> REST --> OD
  CLI --> CMD --> OD
  OD --> DRV
  AUTH --> DRV
  DRV --> UC
  DRV --> AS
  UC --> ENT
  UC --> DS
  UC --> DRN
  AS --> DRN
  DRN --> REPO --> ST
  SEC --> OD
  WRK --> UC
  CFG --> SEC
```

## Class diagram — domain

```mermaid
classDiagram
  class TenantEntry {
    +string name
    +Plan plan
    +TenantStatus status
    +int maxAccounts
    +int maxWarehouses
    +int maxUsers
  }
  class SnowflakeAccount {
    +SnowflakeAccountId id
    +string name
    +string region
    +string adminEmail
    +string organizationUrl
    +AccountStatus status
    +long activatedAt
    +isActive() bool
  }
  class ZerocopyConnector {
    +string name
    +string bdcTenantId
    +ConnectorStatus status
    +long enrolledAt
  }
  class SnowflakeWarehouse {
    +string name
    +WarehouseSize size
    +int autoSuspend
    +bool autoResume
    +WarehouseStatus status
    +credits() int
  }
  class SnowflakeDatabase {
    +string name
    +int retentionDays
    +DatabaseStatus status
    +long droppedAt
    +restorableUntil() long
    +isExpired(now) bool
  }
  class DataProductShare {
    +string shareName
    +string dataProductId
    +int tableCount
    +ShareStatus status
    +long lastSyncAt
    +isStale(now) bool
  }
  class SnowflakeRole {
    +string name
    +string[] privileges
    +bool active
  }
  class ProvisioningRequest {
    +string accountName
    +string region
    +string requestedBy
    +ProvisioningStatus status
    +string errorMessage
  }
  TenantEntry "1" --> "*" SnowflakeAccount : owns
  SnowflakeAccount "1" --> "*" ZerocopyConnector
  SnowflakeAccount "1" --> "*" SnowflakeWarehouse
  SnowflakeAccount "1" --> "*" SnowflakeDatabase
  SnowflakeAccount "1" --> "*" DataProductShare
  SnowflakeAccount "1" --> "*" SnowflakeRole
  ZerocopyConnector "0..1" --> "*" DataProductShare
  ProvisioningRequest "0..1" --> "0..1" SnowflakeAccount : creates
```

## State diagrams

### Account

```mermaid
stateDiagram-v2
  [*] --> pending
  pending --> processing
  pending --> active : activate
  pending --> failed
  processing --> active : activate
  processing --> failed
  active --> suspended : suspend (stops warehouses)
  active --> inactive
  suspended --> active : activate
  suspended --> inactive
  inactive --> active : activate
  failed --> pending
  failed --> processing
  failed --> active : activate
```

### Provisioning request

```mermaid
stateDiagram-v2
  [*] --> pending : request (Operate)
  pending --> processing : process
  pending --> completed : complete
  pending --> failed : reject
  pending --> cancelled : cancel
  processing --> completed : complete (creates the account)
  processing --> failed : reject
  failed --> processing : process again
  completed --> [*]
  cancelled --> [*]
```

## Sequence — complete a request

```mermaid
sequenceDiagram
  actor M as Manager
  participant UI as Fiori app
  participant O as OData engine
  participant R as ManageRequestsUseCase
  participant A as ManageAccountsUseCase
  participant S as Repositories
  M->>UI: Complete
  UI->>O: CompleteRequest(id)
  O->>R: complete(tenant, id, "", caller)
  R->>R: scope Manage, state machine
  R->>A: create(account from the request)
  A->>A: name unique, quota of the plan
  A->>S: save account (pending)
  R->>S: save request (completed, resultAccountId)
  R-->>O: request
  O-->>UI: row with the resulting account
```

## Frontend structure

```mermaid
flowchart TB
  C[Component.js + manifest.json] --> APP[App view: ShellBar search, notifications, help, user menu; SideNavigation]
  APP --> OV[Overview: KPIs, quotas, shares that need attention, open requests]
  APP --> LI[Lists: Accounts, Connectors, Warehouses, Databases, Shares, SnowflakeRoles, Requests]
  LI --> AD[AccountDetail: details and one tab per resource]
  APP --> ADM[Admin: users, roles, tenants, audit log]
  TF[table fragments, one per resource] -.-> LI & AD
  LC[ListController: filters] -.-> LI
  BC[BaseController: dialogs, operations, navigation] -.-> LC & OV & AD & ADM
  M[model: models, dialogs, formatter, session, settings, notifications] -.-> BC
```
