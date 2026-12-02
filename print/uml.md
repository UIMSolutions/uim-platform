# UML — UIM Print Service

Diagrams of the backend in [backend/source/uim/platform/print/](backend/source/uim/platform/print/) and its
adapters. Mermaid; the names are those of the code.

## 1. Domain model

```mermaid
classDiagram
  direction LR
  class PrintQueue {
    string name
    PrintQueueStatus status
    PrinterId printerId
    string location
    string costCenter
    string paperFormat
    bool isDefault
    int maxRetries
    int retentionDays
    +acceptsTasks() bool
    +dispatches() bool
  }
  class Printer {
    string name
    PrinterStatus status
    PrinterProtocol protocol
    string host
    int port
    string queueName
    string[] supportedFormats
    string[] supportedPaperFormats
    bool colorCapable
    bool duplexCapable
    PrintClientId clientId
    +uri() string
    +supportsFormat(f) bool
  }
  class PrintClient {
    string name
    PrintClientStatus status
    string clientVersion
    string hostName
    string ipAddress
    long lastSeenAt
    string tokenHash «sha256, never exposed»
    +isSilentAt(now, timeout) bool
  }
  class PrintDocument {
    string fileName
    string mimeType
    DocumentFormat format
    string content «Base64, write-only»
    string storageUri
    long sizeBytes
    string checksum «sha256»
    long expiresAt
    +isExpiredAt(now) bool
  }
  class PrintTask {
    string jobName
    PrintQueueId queueId
    PrintDocumentId documentId
    string senderApplication
    PrintTaskStatus status
    int copies
    string paperFormat
    bool colorPrint
    bool duplexPrint
    string tray
    int priority
    string errorMessage
    int retryCount
    string clientId
    long fetchedAt
    long finishedAt
    +isOpen() bool
  }
  class UserAccount {
    string displayName
    string email
    string language
    string passwordHash «PBKDF2, never exposed»
    string[] roles
    bool locked
    int failedLogins
    long lockedUntil
    +isLockedAt(now) bool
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
  class TenantEntity {
    <<mixin>>
    Id id
    TenantId tenantId
    long createdAt
    UserId createdBy
    long updatedAt
    UserId updatedBy
  }
  PrintTask --> PrintQueue : queued in
  PrintTask --> PrintDocument : prints
  PrintQueue --> Printer : routes to
  Printer --> PrintClient : driven by
  UserAccount --> Role : has
  PrintQueue ..|> TenantEntity
  Printer ..|> TenantEntity
  PrintClient ..|> TenantEntity
  PrintDocument ..|> TenantEntity
  PrintTask ..|> TenantEntity
  UserAccount ..|> TenantEntity
  Role ..|> TenantEntity
  LogEntry ..|> TenantEntity
```

Pure domain services: `lifecycle` (`canTransition`, `transition`, `isOpenStatus`), `formats` (MIME ↔ format,
Base64 inspection, SHA-256), `roles` (built-in roles, `effectiveScopes`). Value types: typed ids, `Caller`
(scopes, `requireOwnerOr`), host and time helpers. Every rule violation is a `PrintException` with a kind
(`invalid`, `notFound`, `conflict`, `ruleViolation`, `unauthorized`, `forbidden`) and a message key of the
English/German catalog.

## 2. Hexagonal components

```mermaid
flowchart LR
  subgraph Presentation["presentation (driving adapters)"]
    ODATA[OData v4 controller<br/>ODataEngine + EDM model]
    REST[PrtApiController<br/>/api/v1/print]
    CLIENTAPI[PrintClientController<br/>/api/v1/print/client]
    AUTH[AuthController<br/>/auth]
    WEB[FrontendController<br/>/app]
    CLI[uim-print-cli]
    GUI[GtkD entity browser]
  end
  subgraph Ports["ports"]
    UC[[IManageQueues · IManagePrinters · IManageClients<br/>IManageDocuments · IManageTasks · IPrintClientProtocol<br/>IHousekeeping · IAuthenticate · IManageUsers · IManageRoles · IAuditLog]]
    REPO[[IPrtRepository&lt;E,Id&gt; · ILogEntryRepository]]
    GW[[IClock · IPasswordHasher · ITokenIssuer · IClientTokenService]]
    MSG[[IAuditTrail]]
    UOW[[IPrtUnitOfWork]]
  end
  subgraph Application["application"]
    IA[ResourceInteractor&lt;E,Id,Input&gt;<br/>Manage*UseCase · ClientProtocolUseCase<br/>HousekeepingUseCase · AccessUseCase]
    SVC[Statistics · Capabilities · Demo data]
  end
  subgraph Domain["domain"]
    ENT[Entities · lifecycle · formats · roles · messages]
  end
  subgraph Persistence["persistence (driven adapters)"]
    DOCREPO[DocumentRepository&lt;E,Id&gt; + mappers]
    STORE[(Memory · JSON file · SQLite · MongoDB)]
  end
  subgraph Infrastructure["infrastructure"]
    SEC[Hs256 issuer/verifier · Rs256 (XSUAA)<br/>PBKDF2 · SHA-256 client tokens]
    LOG[LoggingAuditTrail]
    WRK[HousekeepingWorker]
    CFG[PrtConfig · PrtContainer]
  end
  ODATA & REST & CLI & GUI --> UC
  CLIENTAPI --> UC
  AUTH --> UC
  WRK --> UC
  UC -.implemented by.-> IA
  IA --> ENT
  IA --> REPO & GW & MSG & UOW
  REPO -.implemented by.-> DOCREPO --> STORE
  GW -.implemented by.-> SEC
  MSG -.implemented by.-> LOG
  CFG -->|wires| IA
```

REST, the CLI and the GUI call the **same OData engine** as the OData endpoint, so validation, scope checks and
answers are identical on every channel.

## 3. Print task life cycle

```mermaid
stateDiagram-v2
  [*] --> pending : submit (Print)
  pending --> fetched : client fetch
  fetched --> processing : client reports
  fetched --> printed : client reports
  processing --> printed : client reports
  fetched --> failed : client reports error
  processing --> failed : client reports error
  fetched --> pending : client releases
  failed --> pending : retry (retryCount < maxRetries)
  pending --> cancelled : cancel
  fetched --> cancelled : cancel
  processing --> cancelled : cancel
  failed --> cancelled : cancel
  printed --> [*]
  cancelled --> [*]
```

## 4. Authorization of a call

```mermaid
flowchart TD
  R[HTTP request] --> M{mode}
  M -->|xsuaa| X[Rs256 verifier<br/>token of the approuter]
  M -->|jwt| J[Hs256 verifier<br/>token of /auth/login]
  M -->|open| O[trusted caller<br/>X-Tenant-Id / X-User-Id]
  X & J --> C[RequestContext: tenant zid, user, scopes]
  C --> E{entity set / action scope<br/>e.g. Tasks write = Print}
  E -->|missing| F403[403 Missing scope]
  E -->|ok| U[use case with Caller]
  O --> U
  U --> W{data rule}
  W -->|own task / document?| OWN{owner + Print<br/>or Operate / Manage}
  OWN -->|no| F403b[403 notOwner]
  W -->|business rule| BR[422 e.g. format unsupported]
  OWN -->|yes| OK[change + audit entry]
```

Print clients bypass user authentication and authenticate by client token
(`IPrintClientProtocol.authenticate`) — they can only see tasks of their own printers.

## 5. Sequence — login with the built-in JWT

```mermaid
sequenceDiagram
  actor U as User
  participant UI as Fiori app
  participant A as AuthController
  participant UC as AccessUseCase
  participant H as Pbkdf2PasswordHasher
  participant T as Hs256TokenIssuer
  UI->>A: GET /auth/config
  A-->>UI: {mode: "jwt", loginRequired: true}
  U->>UI: user, password (login dialog)
  UI->>A: POST /auth/login
  A->>UC: login(tenant, user, password)
  UC->>H: verify(password, hash)
  alt wrong / unknown / locked
    UC-->>A: unauthorized (5 failures → temporary lock)
    A-->>UI: 401 (localized)
  else ok
    UC->>UC: scopes = effectiveScopes(roles)
    UC->>T: issue(tenant, user, scopes)
    T-->>UC: HS256 JWT (exp, jti, zid, scope[], roles[])
    UC-->>A: LoginResult (audit: login.succeeded)
    A-->>UI: {access_token, expires_in, user}
  end
  UI->>UI: sessionStorage, ODataModel with Authorization: Bearer
```

## 6. Sequence — print a document and a print client prints it

```mermaid
sequenceDiagram
  actor App as Business application / user
  participant API as REST / OData
  participant TU as ManageTasksUseCase
  participant DU as ManageDocumentsUseCase
  participant S as Document store
  participant C as Print client
  participant CP as ClientProtocolUseCase
  App->>API: POST /api/v1/print/print {fileName, content, queueId, copies}
  API->>TU: print(PrintJobCommand)
  TU->>DU: create document (Base64 → size, sha256, format)
  TU->>TU: queue accepts? document valid? printer supports format/color/duplex?
  TU->>S: save task (pending) — audit task.created
  API-->>App: 201 task
  loop polling
    C->>CP: GET /client/tasks (PrintClient token)
    CP->>CP: authenticate(token) → printers of client → dispatching queues
    CP->>S: pending tasks by priority, age → fetched (batch)
    CP-->>C: tasks + document metadata + printer URI
  end
  C->>CP: GET /client/documents/{id}
  CP-->>C: bytes (only for tasks it fetched)
  C->>C: print on ipp://… / raw-socket://…
  C->>CP: POST /client/tasks/{id}/status {printed}
  CP->>S: transition → printed (audit task.printed)
```

## 7. Housekeeping

```mermaid
sequenceDiagram
  participant W as HousekeepingWorker (timer)
  participant H as HousekeepingUseCase
  participant S as Store (one batch)
  W->>H: run(tenant) every housekeepingIntervalSeconds
  H->>S: remove audit entries older than logRetentionDays
  H->>S: remove finished tasks older than queue.retentionDays
  H->>S: remove expired documents without open tasks
  H->>S: active clients silent > clientTimeoutSeconds → inactive
  H-->>W: HousekeepingResult → metrics (/health)
```

## 8. Language of a request

```mermaid
flowchart LR
  REQ[request] --> L{sap-language?}
  L -->|yes| LANG
  L -->|no| AL[Accept-Language] --> LANG[en / de per vibe.d task]
  LANG --> EX[PrintException key + args]
  EX --> CAT[catalog en / de] --> MSG[localized message in JSON / OData error]
```

The Fiori app sends its UI language (profile of the signed-in user, else the switch / browser) as
`Accept-Language`; the CLI uses `--lang` or `LANG`.

## 9. Deployment

```mermaid
flowchart LR
  subgraph BTP["SAP BTP Cloud Foundry (mta.yaml)"]
    AR[print-approuter<br/>Fiori app + XSUAA login]
    SRV[print-srv<br/>D binary]
    XS[(print-xsuaa)]
    MG[(print-mongodb)]
    CF[(print-config)]
  end
  U[Browser] --> AR -->|forwardAuthToken| SRV
  AR --- XS
  SRV --- XS & MG & CF
  PC[Print client on site] -->|PrintClient token| SRV
  subgraph K8S["Kubernetes (k8s/)"]
    POD[print-service pod<br/>sqlite on PVC or MongoDB]
  end
```
