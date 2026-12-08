# UML — UIM Logistics Management Service

These diagrams use Mermaid and show the domain model, the hexagonal components, the life cycles of the documents, the
document flow, task confirmation, authorization, the login, housekeeping, the language of a request and the
deployment. See [README.md](README.md) for the concepts and [nafv4.md](nafv4.md) for the architecture description.

## 1. Domain model

```mermaid
classDiagram
  direction LR
  class Carrier {
    CarrierId id
    TenantId tenantId
    string name
    string code
    CarrierStatus status
    string[] transportModes
    string contactEmail
    string contactPhone
    string street, postalCode, city, country
    string taxId
    offers(mode) bool
  }
  class Location {
    LocationId id
    string name
    string code
    LocationType locationType
    LocationStatus status
    string street, postalCode, city, country
    isWarehouse() bool
  }
  class FreightOrder {
    FreightOrderId id
    string number
    FreightOrderStatus status
    string statusMessage
    TransportMode transportMode
    double weightKg
    double volumeM3
    string plannedDeparture
    string plannedArrival
    long actualDeparture
    long actualArrival
  }
  class Shipment {
    ShipmentId id
    string number
    LogisticsDirection direction
    ShipmentStatus status
    string partnerId, partnerName
    string trackingNumber
    string plannedDate
    long actualDate
  }
  class Delivery {
    DeliveryId id
    string number
    LogisticsDirection direction
    DeliveryStatus status
    string partnerId, partnerName
    string deliveryAddress
    string plannedDate
    long actualDate
    isOverdueAt(time) bool
  }
  class DeliveryItem {
    DeliveryItemId id
    string itemNumber
    string productId
    string productDescription
    double quantity
    string unit
    double weightKg
    double volumeM3
  }
  class WarehouseOrder {
    WarehouseOrderId id
    string number
    WarehouseOrderStatus status
    string assignedTo
    string dueAt
  }
  class WarehouseTask {
    WarehouseTaskId id
    string number
    WarehouseTaskType taskType
    WarehouseTaskStatus status
    string sourceBin
    string destinationBin
    string productId
    double quantity
    double confirmedQuantity
    string unit
    string assignedTo
    long confirmedAt
  }
  class UserAccount {
    UserAccountId id
    string displayName
    string email
    string language
    string passwordHash
    string[] roles
    bool locked
  }
  class Role {
    RoleId id
    string name
    string[] scopes
    bool builtIn
  }
  class LogEntry {
    LogEntryId id
    LogCategory category
    LogSeverity severity
    string eventType
    string subject
    string message
    string details
  }
  FreightOrder "*" --> "1" Location : origin
  FreightOrder "*" --> "1" Location : destination
  FreightOrder "*" --> "0..1" Carrier
  Shipment "*" --> "0..1" FreightOrder
  Shipment "*" --> "1" Location
  Delivery "*" --> "0..1" Shipment
  Delivery "*" --> "1" Location
  Delivery "1" *-- "*" DeliveryItem
  WarehouseOrder "*" --> "0..1" Delivery
  WarehouseOrder "*" --> "1" Location : warehouse
  WarehouseOrder "1" *-- "*" WarehouseTask
  UserAccount "*" --> "*" Role
```

Every entity is a `TenantEntity` with `createdAt`, `createdBy`, `updatedAt` and `updatedBy`. Document numbers come from
per-type number ranges (`FO-`, `SH-`, `DL-`, `WO-`, `WT-` + six digits) and cannot be changed.

### Domain services

| Module | Content |
|---|---|
| `domain/services/transitions.d` | `successors(status)` for every document type, `requireTransition`, `isFinal`, `orderStatusAfterTasks` |
| `domain/services/roles.d` | Built-in roles (Viewer, WarehouseOperator, TransportPlanner, LogisticsManager, Administrator), `effectiveScopes` |
| `domain/types/names.d` | Codes, document numbers (`nextDocumentNumber`), bins, units, products, countries, phone numbers, amounts |
| `domain/types/scopes.d` | Read, Execute, Plan, Configure, Admin with implications; `Caller`, `statusChangeScope` |
| `domain/exceptions/messages.d` | English and German message catalog |

## 2. Hexagonal components

```mermaid
flowchart LR
  subgraph Presentation["presentation (driving adapters)"]
    ODATA[OData v4 controller<br/>LgmODataEngine + EDM model]
    REST[LgmApiController<br/>/api/v1/logistics]
    AUTH[AuthController<br/>/auth]
    HEALTH[LgmHealthController<br/>/health]
    WEB[FrontendController<br/>/app]
    CLI[uim-logistics-cli]
    GUI[GtkD entity browser]
  end
  subgraph Ports["ports"]
    UC[[IManageCarriers · IManageLocations<br/>IManageFreightOrders · IManageShipments<br/>IManageDeliveries · IManageDeliveryItems<br/>IManageWarehouseOrders · IManageWarehouseTasks<br/>IHousekeeping · IAuthenticate · IManageUsers · IManageRoles · IAuditLog]]
    REPO[[ILgmRepository&lt;E,Id&gt; · ILogEntryRepository]]
    GW[[IClock · IPasswordHasher · ITokenIssuer]]
    MSG[[IAuditTrail]]
    UOW[[ILgmUnitOfWork]]
  end
  subgraph Application["application"]
    IA[ResourceInteractor · Manage*UseCase<br/>HousekeepingUseCase · AccessUseCase · AuditLogUseCase]
    SVC[LgmStatisticsService · Capabilities · Demo data]
  end
  subgraph Domain["domain"]
    ENT[Entities · transitions · roles · names · scopes · EN/DE messages]
  end
  subgraph Persistence["persistence (driven adapters)"]
    DOCREPO[DocumentRepository&lt;E,Id&gt;<br/>entity ↔ record mapping]
    STORE[(Memory · JSON file · SQLite · MongoDB)]
  end
  subgraph Infrastructure["infrastructure"]
    SEC[SecuritySetup · Hs256TokenIssuer · Pbkdf2PasswordHasher]
    CFG[LgmConfig loader]
    I18N[withLanguage · localizedMessage]
    LOG[LoggingAuditTrail]
    WRK[HousekeepingWorker]
    CONT[LgmContainer composition root]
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

REST, CLI and GUI all call the same `LgmODataEngine`. That makes validation, authorization, derived facts (names of
referenced objects, counts, totals, progress, `overdue`) and error messages identical on every channel.

## 3. Life cycles

```mermaid
stateDiagram-v2
  direction LR
  state FreightOrder {
    [*] --> draft
    draft --> planned : carrier active + offers mode, dates
    planned --> draft
    planned --> inTransit : actualDeparture
    inTransit --> delivered : actualArrival, delivers shipments
    draft --> fo_cancelled
    planned --> fo_cancelled
    fo_cancelled: cancelled
  }
  state Shipment {
    [*] --> s_created
    s_created: created
    s_inProgress: inProgress
    s_shipped: shipped
    s_delivered: delivered
    s_cancelled: cancelled
    s_created --> s_inProgress
    s_inProgress --> s_shipped : all deliveries packed
    s_shipped --> s_delivered
    s_created --> s_cancelled
    s_inProgress --> s_cancelled
  }
```

```mermaid
stateDiagram-v2
  direction LR
  state Delivery {
    [*] --> created
    created --> picking : has items
    picking --> packed
    packed --> shipped : with its shipment
    shipped --> delivered
    created --> d_cancelled
    picking --> d_cancelled
    packed --> d_cancelled
    d_cancelled: cancelled (no open warehouse orders)
  }
  state WarehouseOrder {
    [*] --> o_created
    o_created: created
    o_released: released
    o_inProgress: inProgress
    o_completed: completed
    o_cancelled: cancelled
    o_created --> o_released : has tasks, queues them
    o_released --> o_inProgress : first task started
    o_inProgress --> o_completed : last task done
    o_created --> o_cancelled
    o_released --> o_cancelled
    o_inProgress --> o_cancelled : cancels open tasks
  }
  state WarehouseTask {
    [*] --> t_created
    t_created: created
    t_queued: queued
    t_inProgress: inProgress
    t_confirmed: confirmed
    t_cancelled: cancelled
    t_created --> t_queued : order released
    t_created --> t_inProgress
    t_queued --> t_inProgress
    t_queued --> t_confirmed : confirm in one step
    t_inProgress --> t_confirmed : confirm(quantity, bin)
    t_created --> t_cancelled
    t_queued --> t_cancelled
    t_inProgress --> t_cancelled
  }
```

Carriers move freely between `active`, `inactive` and `suspended` (scope Configure). Documents can be changed only in
their early statuses and deleted only when new or cancelled.

## 4. Document flow

```mermaid
flowchart LR
  FO[Freight order<br/>FO-000001] -->|carries| SH[Shipment<br/>SH-000001]
  SH -->|bundles| DL[Delivery<br/>DL-000001]
  DL -->|has| IT[Items<br/>000010, 000020]
  DL -->|picked by| WO[Warehouse order<br/>WO-000001]
  WO -->|has| WT[Tasks<br/>WT-000001 …]
  WT -. last confirmed .-> WO
  SH -. shipped: ships .-> DL
  FO -. delivered: delivers .-> SH
  FO -. delivered: delivers .-> DL
```

Solid arrows are references; dotted arrows are status changes that ripple. Cancelling a freight order or a shipment
releases its children instead of cancelling them.

## 5. Sequence: an operator confirms a task

```mermaid
sequenceDiagram
  actor O as Warehouse operator
  participant UI as Fiori app (Warehouse page)
  participant E as LgmODataEngine
  participant UC as ManageWarehouseTasksUseCase
  participant D as transitions.d
  participant R as Repositories (unit of work)
  participant L as LoggingAuditTrail
  O->>UI: Confirm WT-000002, quantity 3
  UI->>E: POST ConfirmWarehouseTask {id, quantity: 3}
  E->>E: enforce scope Execute
  E->>UC: confirm(ConfirmTaskRequest)
  UC->>D: requireTransition(queued ⇒ inProgress, confirmed)
  UC->>UC: bin rules (requireBins)
  UC->>R: batch: save task, syncOrder
  R->>D: orderStatusAfterTasks(released, tasks)
  D-->>R: completed
  R->>R: save warehouse order
  UC->>L: warehouseTask.confirmed
  UC->>L: warehouseTask.difference (warning: planned 4, confirmed 3)
  E-->>UI: task (status confirmed, difference −1)
  UI-->>O: "WT-000002 is now Confirmed."
```

## 6. Authorization of a call

```mermaid
flowchart TD
  A[HTTP request] --> B{authentication mode}
  B -- open --> T[Caller.system: every scope]
  B -- jwt / xsuaa --> C{valid bearer token?}
  C -- no --> R401[401]
  C -- yes --> D[RequestContext: tenant zid, user, scopes]
  D --> E{entity set / action scope<br/>LgmODataEngine.enforceScopes}
  E -- missing --> R403[403 Missing scope]
  E -- ok --> F[use case with the caller's scopes]
  T --> F
  F --> G{"use case scope check<br/>Read · Execute · Plan (⊇ Execute) · Configure (⊇ Plan) · Admin<br/>cancelling needs Plan"}
  G -- missing --> R403b[403]
  G -- ok --> H[business rules: status network, references, bins]
  H -- violated --> R422[409 conflict / 422 rule violation]
  H -- ok --> OK[200 / 201 / 204 + audit entry]
```

## 7. Sequence: login with the built-in JWT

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
  alt wrong password or locked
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

## 8. Housekeeping

```mermaid
sequenceDiagram
  participant W as HousekeepingWorker (timer)
  participant H as HousekeepingUseCase
  participant R as Repositories
  W->>H: run(tenant, system)
  activate H
  H->>R: remove audit log entries older than logRetentionDays
  H->>R: remove warehouse orders (with tasks), deliveries (with items), shipments, freight orders cancelled before cancelledRetentionDays
  deactivate H
  H-->>W: HousekeepingResult {logEntries, cancelledDocuments} → metrics (/health)
```

## 9. Language of a request

```mermaid
sequenceDiagram
  participant B as Browser (sap-language / Accept-Language: de)
  participant M as withLanguage middleware
  participant E as LgmODataEngine
  participant C as Message catalog (EN/DE)
  B->>M: request
  M->>M: normalizeLanguage → task-local "de"
  M->>E: handler
  E->>E: LogisticsException(key, args)
  E->>C: renderMessage("de", key, args)
  C-->>E: "Frachtauftrag 'fo-hh' benötigt zur Planung einen Frachtführer"
  E-->>B: error + Content-Language: de
```

## 10. Deployment

```mermaid
flowchart LR
  subgraph BTP["SAP BTP Cloud Foundry (mta.yaml)"]
    AR[logistics-approuter<br/>Fiori app]
    SRV[logistics-srv<br/>uim-logistics-platform-service]
    XS[(XSUAA)]
    MDB[(MongoDB)]
    CFGS[(logistics-config<br/>user-provided)]
    AR -- forwardAuthToken --> SRV
    AR --- XS
    SRV --- XS
    SRV --- MDB
    SRV --- CFGS
  end
  subgraph K8S["Kubernetes (k8s/)"]
    POD[Deployment logistic-management<br/>container :8119]
    CM[(ConfigMap<br/>LOGISTICS_*)] --- POD
    SEC[(Secret: JWT secret,<br/>admin password, Mongo URI)] --- POD
  end
  USER((Browser)) --> AR
  USER --> POD
  SCAN((Scanners / applications)) -- "POST /warehousetasks/{id}/confirm<br/>(scope Execute)" --> AR
```
