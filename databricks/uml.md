# UML — UIM Databricks Platform Service

These diagrams describe the backend in
[backend/source/uim/platform/databricks/](backend/source/uim/platform/databricks/) and its adapters. They are drawn in
Mermaid and use the names from the code.

## 1. Domain model

```mermaid
classDiagram
  direction LR
  class Workspace {
    string name
    string region
    CloudProvider cloudProvider
    WorkspaceTier tier
    WorkspaceStatus status
    string url
    string storageRoot
    string credentialId
    +isRunning() bool
    +effectiveUrl() string
  }
  class Cluster {
    WorkspaceId workspaceId
    string name
    ClusterType clusterType
    ClusterState state
    string sparkVersion
    string nodeType
    int numWorkers
    bool autoscaleEnabled
    int autoscaleMinWorkers
    int autoscaleMaxWorkers
    int autoTerminationMinutes
    bool photonEnabled
    string[] tags
    long lastActivityAt
    +isActive() bool
    +activeWorkers() int
    +isIdleAt(now) bool
  }
  class SqlWarehouse {
    WorkspaceId workspaceId
    string name
    WarehouseType warehouseType
    WarehouseSize size
    WarehouseState state
    int minClusters
    int maxClusters
    int autoStopMinutes
    bool photonEnabled
    +isIdleAt(now) bool
    +jdbcUrl(workspaceUrl) string
  }
  class Notebook {
    WorkspaceId workspaceId
    string path
    string name
    NotebookLanguage language
    NotebookFormat format
    string content
    int revision
  }
  class Job {
    WorkspaceId workspaceId
    string name
    JobStatus status
    JobTaskType taskType
    string notebookPath
    string entryPoint
    ClusterId clusterId
    SqlWarehouseId warehouseId
    string schedule
    int maxRetries
    int timeoutSeconds
    int maxConcurrentRuns
    string parameters
    +isScheduled() bool
  }
  class JobRun {
    JobId jobId
    WorkspaceId workspaceId
    int runNumber
    RunState state
    RunTrigger trigger
    int attempt
    string retryOf
    string clusterId
    string parameters
    long startedAt
    long endedAt
    +isActive() bool
    +durationSeconds(now) long
  }
  class DeltaTable {
    WorkspaceId workspaceId
    string catalogName
    string schemaName
    string tableName
    TableType tableType
    TableFormat format
    string storageLocation
    string viewDefinition
    string[] columns
    +fullName() string
  }
  class DataProduct {
    WorkspaceId workspaceId
    string name
    string provider
    string sourceSystem
    string version
    DataProductStatus status
    ShareMode shareMode
    string targetCatalog
    string targetSchema
    long lastSyncAt
  }
  class MlExperiment {
    WorkspaceId workspaceId
    string name
    string artifactLocation
    ExperimentStage lifecycleStage
  }
  class MlModel {
    WorkspaceId workspaceId
    string name
    MlExperimentId experimentId
    ModelStage stage
    int latestVersion
    string source
  }
  class UserAccount {
    string displayName
    string email
    string language
    string passwordHash
    string[] roles
    bool locked
    int failedLogins
    long lockedUntil
    +isLockedAt(now) bool
    +recordFailure(now, max, lock)
  }
  class Role {
    string name
    string[] scopes
    bool builtIn
  }
  class LogEntry {
    LogCategory category
    LogSeverity severity
    string eventType
    string subject
    string message
    string details
  }
  Workspace "1" o-- "*" Cluster
  Workspace "1" o-- "*" SqlWarehouse
  Workspace "1" o-- "*" Notebook
  Workspace "1" o-- "*" Job
  Workspace "1" o-- "*" DeltaTable
  Workspace "1" o-- "*" DataProduct
  Workspace "1" o-- "*" MlExperiment
  Workspace "1" o-- "*" MlModel
  Job "*" --> "0..1" Cluster : clusterId
  Job "*" --> "0..1" SqlWarehouse : warehouseId
  Job "*" ..> "0..1" Notebook : notebookPath
  Job "1" *-- "*" JobRun
  JobRun "0..1" --> "0..1" JobRun : retryOf
  MlModel "*" --> "0..1" MlExperiment : experimentId
  UserAccount "*" --> "1..*" Role : roles
```

Every entity mixes in `TenantEntity!(Id)` from `uim.service`, which provides `id`, `tenantId`, `createdAt`,
`createdBy` (the **owner**), `updatedAt` and `updatedBy`. Failures are thrown as `DatabricksException`. It has a kind
(`invalid`, `notFound`, `conflict`, `ruleViolation`, `unauthorized`, `forbidden`) and a message key from the
English/German catalog.

## 2. Hexagonal components

```mermaid
flowchart LR
  subgraph Presentation["presentation (driving adapters)"]
    ODATA[OData v4 controller<br/>DbxODataEngine + EDM model]
    REST[DbxApiController<br/>/api/v1/databricks]
    AUTH[AuthController<br/>/auth]
    HEALTH[DbxHealthController<br/>/health]
    WEB[FrontendController<br/>/app]
    CLI[uim-databricks-cli]
    GUI[GtkD entity browser]
  end
  subgraph Ports["ports"]
    UC[[IManageWorkspaces · IManageClusters · IManageWarehouses<br/>IManageNotebooks · IManageJobs · IManageRuns · IManageTables<br/>IManageDataProducts · IManageExperiments · IManageModels<br/>IHousekeeping · IAuthenticate · IManageUsers · IManageRoles · IAuditLog]]
    REPO[[IDbxRepository&lt;E,Id&gt; · ILogEntryRepository]]
    GW[[IClock · IPasswordHasher · ITokenIssuer]]
    MSG[[IAuditTrail]]
    UOW[[IDbxUnitOfWork]]
  end
  subgraph Application["application"]
    IA[ResourceInteractor · WorkspaceResourceInteractor · OwnedResourceInteractor<br/>Manage*UseCase · ManageRunsUseCase · HousekeepingUseCase · AccessUseCase]
    SVC[Statistics · Capabilities · Demo data]
  end
  subgraph Domain["domain"]
    ENT[Entities · compute / runs / models life cycles · roles · names · EN/DE messages]
  end
  subgraph Persistence["persistence (driven adapters)"]
    DOCREPO[DocumentRepository&lt;E,Id&gt;<br/>entity ↔ record mapping]
    STORE[(Memory · JSON file · SQLite · MongoDB)]
  end
  subgraph Infrastructure["infrastructure"]
    SEC[SecuritySetup · Hs256TokenIssuer · Pbkdf2PasswordHasher]
    CFG[DbxConfig loader]
    I18N[withLanguage · localizedMessage]
    LOG[LoggingAuditTrail]
    WRK[HousekeepingWorker]
    CONT[DbxContainer composition root]
  end
  ODATA & REST & CLI & GUI --> UC
  AUTH --> UC
  UC -.implemented by.-> IA
  IA --> ENT
  IA --> REPO & GW & MSG & UOW
  REPO -.implemented by.-> DOCREPO --> STORE
  GW -.implemented by.-> SEC
  MSG -.implemented by.-> LOG
  WRK --> UC
  CONT --> IA & DOCREPO & SEC & LOG
```

REST, CLI and GUI all call the same `ODataEngine`. That makes validation, authorization, derived facts (workspace
names, counts, last run state) and error messages identical on every channel.

## 3. Job run life cycle

```mermaid
stateDiagram-v2
  [*] --> running : RunJob (free slot)
  [*] --> queued : RunJob (maxConcurrentRuns reached)
  queued --> running : a run of the job finished
  queued --> cancelled : CancelRun
  queued --> skipped : SetRunState
  running --> succeeded : SetRunState
  running --> failed : SetRunState
  running --> timedOut : housekeeping (timeoutSeconds)
  running --> cancelled : CancelRun / workspace stopped
  failed --> [*]
  timedOut --> [*]
  succeeded --> [*]
  cancelled --> [*]
  skipped --> [*]
  note right of failed
    RetryRun creates a new run
    (attempt + 1, trigger retry)
    while attempt ≤ maxRetries
  end note
```

## 4. Cluster, SQL warehouse and model life cycles

```mermaid
stateDiagram-v2
  state Cluster {
    [*] --> terminated
    terminated --> pending : start
    pending --> running
    running --> restarting : restart
    restarting --> running
    running --> resizing : resize
    resizing --> running
    running --> terminating : terminate / idle / workspace stopped
    pending --> terminating
    error --> pending : start
    error --> terminating
    terminating --> terminated
  }
  state Warehouse {
    [*] --> stopped
    stopped --> starting : start / SQL job
    starting --> running
    running --> stopping : stop / idle
    stopping --> stopped
  }
  state Model {
    [*] --> none
    none --> staging : Develop (owner)
    staging --> none
    staging --> production : Operate
    production --> staging : Operate (rollback)
    production --> archived : Operate
    none --> archived : Operate
    staging --> archived : Operate
    archived --> none
    archived --> staging
  }
```

## 5. Authorization of a call

```mermaid
flowchart TD
  A[HTTP request] --> B{authentication mode}
  B -- open --> T[Caller.system: every scope]
  B -- jwt / xsuaa --> C{valid bearer token?}
  C -- no --> R401[401]
  C -- yes --> D[RequestContext: tenant zid, user, scopes]
  D --> E{entity set / action scope<br/>ODataEngine.enforceScopes}
  E -- missing --> R403[403 Missing scope]
  E -- ok --> F[use case with Caller.withScopes]
  T --> F
  F --> G{data dependent check}
  G -- "owned object: owner + Develop,<br/>else Manage (changes) / Operate (runs, compute)" --> H[business rules]
  G -- forbidden --> R403b[403 not owner]
  H -- violated --> R422[422 rule violation]
  H -- ok --> OK[200 / 201 / 204 + audit entry]
```

## 6. Sequence: login with the built-in JWT

```mermaid
sequenceDiagram
  actor U as User
  participant UI as Fiori app (Component.js)
  participant A as AuthController
  participant UC as AccessUseCase
  participant H as Pbkdf2PasswordHasher
  participant I as Hs256TokenIssuer
  participant L as LoggingAuditTrail
  UI->>A: GET /auth/config
  A-->>UI: {mode: jwt, loginRequired: true}
  U->>UI: user, password (language EN/DE)
  UI->>A: POST /auth/login
  A->>UC: login(LoginRequest)
  UC->>H: verify(password, passwordHash)
  alt wrong password
    UC->>L: login.failed (or login.locked)
    UC-->>A: unauthorized
    A-->>UI: 401 (localized message)
  else ok
    UC->>UC: scopes = union(roles.scopes)
    UC->>I: issue(tenant, user, scopes)
    UC->>L: login.succeeded
    A-->>UI: {access_token, expires_in, scope, user}
    UI->>UI: ODataModel with Authorization: Bearer …
  end
```

## 7. Sequence: run a job with a terminated cluster

```mermaid
sequenceDiagram
  actor D as Developer
  participant O as ODataEngine
  participant J as ManageJobsUseCase
  participant S as DbxInteractor.launch
  participant R as Repositories
  participant L as Audit trail
  D->>O: POST RunJob {id: nightly-ingest}
  O->>J: run(t, id, parameters, caller)
  J->>J: requireOwnerOr(owner, Develop, Operate)
  J->>S: launch(job, manual, attempt 1)
  S->>R: workspace running? job active?
  S->>R: cluster terminated → startCluster (pending → running)
  S->>L: cluster.started (reason: job)
  S->>R: running runs < maxConcurrentRuns ?
  alt free slot
    S->>R: save run (running)
    S->>L: run.started
  else slots taken
    S->>R: save run (queued)
    S->>L: run.queued
  end
  O-->>D: Run row (jobName, state, durationSeconds, canRetry)
  Note over S,R: When a run finishes (SetRunState / CancelRun / timeout),<br/>startQueued starts the oldest queued run of the job.
```

## 8. Housekeeping

```mermaid
sequenceDiagram
  participant W as HousekeepingWorker (timer)
  participant H as HousekeepingUseCase
  participant R as Repositories
  W->>H: run(tenant, system)
  activate H
  H->>R: remove log entries older than logRetentionDays
  H->>R: running runs older than job.timeoutSeconds → timedOut, startQueued
  H->>R: remove finished runs older than runRetentionDays
  H->>R: idle clusters (autoTerminationMinutes, no running run) → terminated
  H->>R: idle SQL warehouses (autoStopMinutes) → stopped
  deactivate H
  H-->>W: HousekeepingResult → metrics (/health)
```

## 9. Language of a request

```mermaid
sequenceDiagram
  participant B as Browser (sap-language / Accept-Language: de)
  participant M as withLanguage middleware
  participant E as DbxODataEngine
  participant C as Message catalog (EN/DE)
  B->>M: request
  M->>M: normalizeLanguage → task-local "de"
  M->>E: handler
  E->>E: DatabricksException(key, args)
  E->>C: renderMessage("de", key, args)
  C-->>E: "Cluster 'x' wurde nicht gefunden"
  E-->>B: 404 + Content-Language: de
```

## 10. Deployment

```mermaid
flowchart LR
  subgraph BTP["SAP BTP Cloud Foundry (mta.yaml)"]
    AR[databricks-approuter<br/>Fiori app in resources/]
    SRV[databricks-srv<br/>uim-databricks-platform-service]
    XS[(XSUAA)]
    MDB[(MongoDB)]
    CFGS[(databricks-config<br/>user-provided)]
    AR -- forwardAuthToken --> SRV
    AR --- XS
    SRV --- XS
    SRV --- MDB
    SRV --- CFGS
  end
  subgraph K8S["Kubernetes (k8s/)"]
    POD[Deployment databricks-service<br/>container :8104] --- PVC[(PVC /data<br/>SQLite or file)]
    SEC[(Secret: JWT secret,<br/>admin password, Mongo URI)] --- POD
  end
  USER((Browser)) --> AR
  USER --> POD
```
