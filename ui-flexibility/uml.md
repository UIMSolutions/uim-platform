# UML — UIM UI Flexibility

Diagrams of the UI Flexibility service 3.0 (Mermaid). Source:
[backend/source/uim/platform/ui_flexibility](backend/source/uim/platform/ui_flexibility).

## 1. Domain model

Every entity mixes in `TenantEntity` (`tenantId`, `id`, `createdAt/By`, `updatedAt/By`). References between
entities are ids. CUSTOMER layer changes and variants reference their version; USER layer content references its
owner.

```mermaid
classDiagram
  direction LR
  class FlexApplication {
    string name
    string namespace
    string appVersion
    string owner
    FlexApplicationStatus status
    bool adaptationEnabled
    bool personalizationEnabled
    long validFrom
    long validTo
    +isServedAt(now) bool
  }
  class FlexChange {
    FlexApplicationId applicationId
    FlexLayer layer
    string changeType
    string selector
    string controlType
    string content «JSON»
    string[] dependentSelectors
    FlexVersionId versionId «CUSTOMER»
    string userId «USER»
  }
  class FlexVariant {
    FlexApplicationId applicationId
    string persistencyKey
    FlexVariantType variantType
    string name
    string content «JSON»
    FlexLayer layer
    FlexVisibility visibility
    bool isDefault
    bool executeOnSelect
    FlexVersionId versionId «CUSTOMER»
    string userId «USER»
    +isVisibleTo(user) bool
  }
  class FlexVersion {
    FlexApplicationId applicationId
    long versionNumber
    string title
    FlexVersionStatus status
    FlexVersionId basedOnVersionId
    long activatedAt
    string activatedBy
  }
  class FlexPersonalization {
    FlexApplicationId applicationId
    string userId
    string controlId
    FlexPersonalizationScope scope
    string aspect
    string content «JSON»
    +naturalKey() string
  }
  class UserAccount {
    string displayName
    string email
    string language «en|de»
    string passwordHash «never exposed»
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
  }
  FlexApplication "1" o-- "*" FlexChange
  FlexApplication "1" o-- "*" FlexVariant
  FlexApplication "1" o-- "*" FlexVersion
  FlexApplication "1" o-- "*" FlexPersonalization
  FlexVersion "1" o-- "*" FlexChange : CUSTOMER layer
  FlexVersion "1" o-- "*" FlexVariant : CUSTOMER layer
  FlexVersion "0..1" <-- FlexVersion : basedOn
  UserAccount "*" --> "1..*" Role
  UserAccount "1" o-- "*" FlexPersonalization : owner
```

Enumerations: `FlexLayer` (VENDOR, PARTNER, CUSTOMER_BASE, CUSTOMER, USER), `FlexVersionStatus` (draft, active,
inactive), `FlexVariantType` (filterBar, table, chart, page, dialog), `FlexVisibility` (private, public),
`FlexPersonalizationScope` (control, page, app), `FlexApplicationStatus`, `LogCategory`, `LogSeverity`.

Value objects: typed ids, `Caller` (user, scopes, trusted), scopes with implications, ISO time, canonical JSON
content. Domain services: layer order and layer scopes, built-in roles and effective scopes,
`assembleFlexData`. `FlexibilityException` carries a message key of the English/German catalog.

## 2. Hexagonal components

```mermaid
flowchart LR
  subgraph Driving["Driving adapters (presentation)"]
    UI[Fiori app<br/>OpenUI5, en/de]
    OD[ODataController<br/>/odata/v4/ui-flexibility]
    REST[FlxApiController<br/>/api/v1/flexibility]
    AUTH[AuthController<br/>/auth]
    CLI[CLI]
    GUI[GtkD GUI]
    WK[HousekeepingWorker]
  end
  ENG[FlxODataEngine<br/>model + providers<br/>localized errors]
  subgraph App["Application (use cases)"]
    APPS[ManageApplications]
    CHG[ManageChanges]
    VAR[ManageVariants]
    VER[ManageVersions]
    PER[ManagePersonalizations]
    FD[FlexData]
    ACC[Access: login, profile, users]
    ROL[ManageRoles]
    LOG[AuditLog]
    STA[Statistics]
  end
  subgraph Domain
    ENT[Entities · Caller · scopes<br/>layers · roles · flex data<br/>messages en/de]
  end
  subgraph Driven["Driven adapters"]
    REPO[DocumentRepository ×8]
    MEM[(Memory)]
    FILE[(JSON file)]
    SQL[(SQLite)]
    MONGO[(MongoDB)]
    SEC[PBKDF2 hasher<br/>HS256 issuer]
    AUD[LoggingAuditTrail]
  end
  UI -->|Bearer JWT, Accept-Language| OD & REST & AUTH
  OD & REST & CLI & GUI --> ENG --> App
  REST -->|flex data| FD
  AUTH --> ACC
  WK --> LOG
  App --> ENT
  App -->|ports| REPO & SEC & AUD
  REPO --> MEM & FILE & SQL & MONGO
  AUD --> REPO
```

Ports: `IManageResource!(E, Id, Input)` and the specific use case ports, `IFlxRepository!(E, Id)`,
`IFlxUnitOfWork` (batches: one file write / one SQL transaction), `IClock`, `IPasswordHasher`, `ITokenIssuer`,
`IAuditTrail`; `IDocumentStore` comes from `uim.service`.

## 3. Version life cycle (CUSTOMER layer)

```mermaid
stateDiagram-v2
  [*] --> draft : first CUSTOMER change / variant,<br/>OpenDraft (copy of the active version)
  draft --> active : ActivateVersion (Publish)<br/>versionNumber = max + 1
  draft --> [*] : DiscardDraft (Adapt)
  active --> inactive : another version is activated
  inactive --> active : ActivateVersion (Publish)<br/>only without an open draft
  inactive --> [*] : delete (Publish) or pruning<br/>beyond keepInactiveVersions
  note right of active : read only; served to all users
  note right of draft : editable by key users;<br/>preview with ?draft=true
```

## 4. Authorization of a write

```mermaid
flowchart TD
  R[Request with token] --> V{token valid?}
  V -- no --> E401[401]
  V -- yes --> S{entity set scope<br/>e.g. Changes: Personalize}
  S -- missing --> E403a[403 Missing scope]
  S -- ok --> L{layer scope<br/>USER→Personalize<br/>CUSTOMER→Adapt<br/>delivered→Manage}
  L -- missing --> E403b[403]
  L -- ok --> O{USER layer:<br/>owner or Admin?}
  O -- no --> E403c[403 / 404 for reads]
  O -- yes --> D{CUSTOMER layer:<br/>version is the draft?}
  D -- no --> E422[422 read only]
  D -- yes --> OK[validate · save · audit]
```

## 5. Sequence — login with the built-in JWT

```mermaid
sequenceDiagram
  actor U as User
  participant F as Fiori app
  participant A as AuthController
  participant UC as AccessUseCase
  participant H as Pbkdf2PasswordHasher
  participant T as Hs256TokenIssuer
  participant DB as Repositories
  F->>A: GET /auth/config
  A-->>F: {mode: jwt, loginRequired: true, languages: [en, de]}
  U->>F: user, password (language)
  F->>A: POST /auth/login
  A->>UC: login(tenant, user, password)
  UC->>DB: findById(user)
  UC->>H: verify(password, hash)
  alt wrong / unknown / locked
    UC->>DB: recordFailure (lock after maxFailedLogins)
    UC-->>A: unauthorized (auth.invalidCredentials)
    A-->>F: 401 message in Accept-Language
  else ok
    UC->>DB: roles → effective scopes, recordSuccess
    UC->>T: issue(tenant, user, scopes)
    T-->>UC: JWT {zid, user_name, scope[], roles[], locale, exp}
    A-->>F: {access_token, expires_in, user}
    F->>F: sessionStorage, language of the profile
    F->>F: ODataModel with Authorization: Bearer
  end
```

## 6. Sequence — key user adaptation and activation

```mermaid
sequenceDiagram
  actor K as Key user (Adapt)
  actor P as Publisher
  participant E as FlxODataEngine
  participant C as ManageChanges
  participant V as ManageVersions
  participant DB as Repositories / UnitOfWork
  K->>E: POST Changes {layer: CUSTOMER, …}
  E->>E: set scope Personalize
  E->>C: create(command with Caller)
  C->>C: layer scope Adapt, app accepts, limits, validate
  C->>DB: ensureDraft: batch(save draft, copy active content)
  C->>DB: save change (versionId = draft)
  C-->>K: change {versionStatus: draft}
  P->>E: ActivateVersion {id: draft}
  E->>V: activate(id, Caller)
  V->>DB: batch(active → inactive, draft → active #n, prune)
  V-->>P: version {status: active, versionNumber: n}
```

## 7. Sequence — flex data of an app

```mermaid
sequenceDiagram
  participant App as SAPUI5 app / Fiori preview
  participant R as FlxApiController
  participant FD as FlexDataUseCase
  participant DB as Repositories
  App->>R: GET /api/v1/flexibility/flex/data/{app}[?draft=true]<br/>If-None-Match
  R->>FD: load(tenant, app, Caller, draft)
  FD->>DB: application, versions, changes, variants, personalization
  FD->>FD: assembleFlexData: delivered + served CUSTOMER version<br/>+ USER layer of the caller, apply order, etag
  alt etag unchanged
    R-->>App: 304
  else
    R-->>App: 200 {changes[], variants[], personalization[], etag}
  end
```

## 8. Language of a request

```mermaid
sequenceDiagram
  participant B as Browser (UI5 language de)
  participant M as withLanguage middleware
  participant X as Adapter (OData / REST / auth)
  participant UC as Use case
  B->>M: request, Accept-Language: de
  M->>M: normalizeLanguage → task local "de"
  M->>X: handle
  X->>UC: call
  UC-->>X: FlexibilityException(key, args)
  X->>X: localized("de") via message catalog
  X-->>B: 4xx {message: "Anwendung 'x' wurde nicht gefunden"}, Content-Language: de
```

## 9. Deployment

```mermaid
flowchart LR
  subgraph BTP["SAP BTP Cloud Foundry (mta.yaml)"]
    AR[ui-flexibility-approuter<br/>Fiori app in resources/]
    SRV[ui-flexibility-srv<br/>binary buildpack]
    XS[(XSUAA)]
    MG[(MongoDB service)]
    CFG[(ui-flexibility-config)]
  end
  Browser --> AR
  AR -->|forwardAuthToken| SRV
  AR --- XS
  SRV --- XS
  SRV --> MG
  SRV --- CFG
  subgraph K8s["Kubernetes (k8s/)"]
    POD[ui-flexibility-service<br/>container: server + CLI + frontend]
    PVC[(PVC /data<br/>SQLite)]
    SECRET[[Secret: jwtSecret, adminPassword, mongoUri]]
  end
  POD --> PVC
  SECRET -.-> POD
```
