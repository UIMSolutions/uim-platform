# UML — PostgreSQL Hyperscaler Option Service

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
    UC[Use cases: plans, instances, bindings, configurations, backup policies, database users, extensions, maintenance windows, tenants, users, roles, housekeeping]
    AS[Services: statistics, notifications, search, capabilities, demo data]
  end
  subgraph Domain
    ENT[Entities]
    DS[State machines, schedules, quotas]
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
    +TenantPlan plan
    +TenantStatus status
    +int maxInstances
    +int maxBindings
    +int maxUsers
  }
  class ServicePlan {
    +string name
    +PlanTier tier
    +int memoryGb
    +int storageGb
    +int maxConnections
    +bool multiAzSupported
    +bool available
  }
  class ServiceInstance {
    +string name
    +Hyperscaler hyperscaler
    +string region
    +PostgresVersion engineVersion
    +int memoryGb
    +int storageGb
    +string host
    +int port
    +bool sslEnabled
    +bool multiAz
    +InstanceStatus status
    +isActive() bool
  }
  class ServiceBinding {
    +string name
    +string appId
    +string username
    +SslMode sslMode
    +long expiresAt
    +BindingStatus status
    +isExpiring(now) bool
  }
  class DatabaseUser {
    +string username
    +string[] roles
    +DatabaseUserStatus status
  }
  class DatabaseExtension {
    +string extensionName
    +string extensionVersion
    +string schema_
    +ExtensionStatus status
  }
  class BackupPolicy {
    +string backupWindow
    +int retentionPeriod
    +string backupLocation
    +BackupStatus status
    +long nextBackupAt
    +isOverdue(now) bool
  }
  class MaintenanceWindow {
    +Weekday dayOfWeek
    +int startHourUtc
    +int durationHours
    +MaintenanceStatus status
    +long nextMaintenanceAt
    +isUpcoming(now) bool
  }
  class Configuration {
    +int maxConnections
    +int workMem
    +int sharedBuffersMb
    +string locale
    +string[] auditLogLevels
  }
  TenantEntry "1" --> "*" ServicePlan : owns
  TenantEntry "1" --> "*" ServiceInstance : owns
  ServicePlan "1" --> "*" ServiceInstance : limits
  ServiceInstance "1" --> "*" ServiceBinding
  ServiceInstance "1" --> "*" DatabaseUser
  ServiceInstance "1" --> "*" DatabaseExtension
  ServiceInstance "1" --> "0..1" BackupPolicy
  ServiceInstance "1" --> "0..1" MaintenanceWindow
  ServiceInstance "1" --> "0..1" Configuration
```

## State diagrams

### Instance

```mermaid
stateDiagram-v2
  [*] --> provisioning
  provisioning --> active : activate (Manage)
  provisioning --> failed
  active --> updating
  active --> stopped : stop (Operate)
  active --> failed
  updating --> active : activate
  updating --> failed
  stopped --> active : start (Operate)
  stopped --> failed
  failed --> provisioning
  failed --> active : activate
  failed --> stopped
```

### Backup policy

```mermaid
stateDiagram-v2
  [*] --> enabled
  enabled --> running : run
  running --> succeeded : plans the next backup
  running --> failed : with a reason
  succeeded --> running : run
  failed --> running : run
  enabled --> disabled
  succeeded --> disabled
  failed --> disabled
  disabled --> enabled
```

## Sequence — bind an application

```mermaid
sequenceDiagram
  actor M as Manager
  participant UI as Fiori app
  participant O as OData engine
  participant B as ManageBindingsUseCase
  participant S as Repositories
  M->>UI: New Binding
  UI->>O: POST Bindings
  O->>B: create(command)
  B->>B: scope Manage
  B->>S: instance and its other bindings
  B->>B: name unique, instance active, expiry ahead, quota, SSL
  B->>B: generate the database user
  B->>S: save binding (active)
  B-->>O: binding
  O-->>UI: row with the connection details
```

## Frontend structure

```mermaid
flowchart TB
  C[Component.js + manifest.json] --> APP[App view: ShellBar search, notifications, help, user menu; SideNavigation]
  APP --> OV[Overview: KPIs, quotas, instances and backups that need attention]
  APP --> LI[Lists: Instances, Bindings, DatabaseUsers, Extensions, BackupPolicies, MaintenanceWindows, Configurations, Plans]
  LI --> ID[InstanceDetail: details and one tab per resource]
  APP --> ADM[Admin: users, roles, tenants, audit log]
  TF[table fragments, one per resource] -.-> LI & ID
  LC[ListController: filters] -.-> LI
  BC[BaseController: dialogs, operations, navigation] -.-> LC & OV & ID & ADM
  M[model: models, dialogs, formatter, session, settings, notifications] -.-> BC
```
