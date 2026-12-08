# UML — UIM Feature Flags Service

These diagrams use Mermaid. They cover:

* the domain model and the hexagonal components;
* the life cycle of a flag;
* the evaluation of a flag, a request of the evaluation API and the counting of evaluations;
* authorization, the login, housekeeping and the language of a request;
* the header of the Fiori app (search, notifications, user menu);
* the deployment.

See [README.md](README.md) for the concepts and [nafv4.md](nafv4.md) for the architecture description.

## 1. Domain model

```mermaid
classDiagram
  direction LR
  class Instance {
    InstanceId id
    TenantId tenantId
    string name
    string description
    InstanceEnvironment environment
    string[] labels
  }
  class FeatureFlag {
    FlagId id
    InstanceId instanceId
    string name
    string description
    FlagType type_
    FlagState state
    string[] variations
    string defaultVariation
    string offVariation
    long expiresAt
    string owner
    string[] labels
    long evaluationCount
    long lastEvaluatedAt
    isEnabled() bool
    isArchived() bool
    isTemporary() bool
    isExpiredAt(now) bool
  }
  class Rule {
    RuleId id
    FlagId flagId
    InstanceId instanceId
    string name
    RuleType ruleType
    int priority
    bool enabled
    string variation
    string[] identifiers
    int percentage
    string attribute
    RuleOperator operator_
    string[] values
    long matchedCount
    long lastMatchedAt
  }
  class UserAccount {
    UserAccountId id
    string displayName
    string email
    string language
    string passwordHash
    string[] roles
    bool locked
    int failedLogins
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
  class FlagType {
    <<enumeration>>
    boolean
    string
    number
    json
  }
  class FlagState {
    <<enumeration>>
    enabled
    disabled
    archived
  }
  class RuleType {
    <<enumeration>>
    identifiers
    percentage
    attribute
  }
  class RuleOperator {
    <<enumeration>>
    equals · notEquals · in · notIn
    contains · startsWith · endsWith
    greaterThan · lessThan
  }
  Instance "1" o-- "0..*" FeatureFlag : flags
  FeatureFlag "1" o-- "0..*" Rule : rules (by priority)
  Rule ..> FeatureFlag : serves one of its variations
  UserAccount "0..*" --> "1..*" Role : roles
  FeatureFlag --> FlagType
  FeatureFlag --> FlagState
  Rule --> RuleType
  Rule --> RuleOperator
```

Every entity also carries `tenantId`, `createdAt`, `createdBy`, `updatedAt` and `updatedBy` (the `TenantEntity`
mixin of uim-framework 26.12.1, with `SysTime` audit times).

### Domain services

| Module | Function |
|---|---|
| `domain/services/evaluation.d` | `evaluateFlag(flag, rules, context)` → `EvaluationOutcome` (variation, reason, rule); `orderedRules`; `ruleMatches`; `rolloutBucket(flagName, identifier)`; `compareAttribute` |
| `domain/entities/flag.d` | `defaultVariations(type)`, `canonicalVariation(type, value)`, `requireVariations` (boolean: exactly true/false; others 2–20 distinct values valid for the type) |
| `domain/entities/rule.d` | `ruleSummary(rule)`: "plan in gold, platinum", "25 %", "ada, grace" |
| `domain/services/roles.d` | Built-in roles and the scopes they grant |
| `domain/exceptions/messages.d` | EN/DE catalog of errors, rules, notifications and change texts |

## 2. Hexagonal components

```mermaid
flowchart LR
  subgraph Presentation["presentation (driving adapters)"]
    ODATA[OData v4 controller<br/>FflODataEngine + EDM model]
    REST[FflApiController<br/>/api/v1/feature-flags<br/>evaluation API · notifications · search]
    AUTH[AuthController<br/>/auth]
    HEALTH[FflHealthController<br/>/health]
    WEB[FrontendController<br/>/app]
    CLI[uim-feature-flags-cli]
    GUI[GtkD entity browser]
  end
  subgraph Ports["ports"]
    UC[["IManageInstances · IManageFlags · IManageRules<br/>IEvaluateFlags · IHousekeeping<br/>IAuthenticate · IManageUsers · IManageRoles · IAuditLog"]]
    SVCP[["IFflStatisticsService · INotifications · ISearch"]]
    REPO[["IInstanceRepository · IFlagRepository · IRuleRepository<br/>IUserAccountRepository · IRoleRepository · ILogEntryRepository"]]
    GW[["IClock · IPasswordHasher · ITokenIssuer · IEvaluationCounter"]]
    MSG[[IAuditTrail]]
    UOW[[IFflUnitOfWork]]
  end
  subgraph Application["application"]
    IA["ManageInstancesUseCase · ManageFlagsUseCase · ManageRulesUseCase<br/>EvaluateFlagsUseCase · HousekeepingUseCase<br/>AccessUseCase · ManageRolesUseCase · AuditLogUseCase"]
    SVC["FflStatisticsService · NotificationService · SearchService<br/>Capabilities · Demo data"]
  end
  subgraph Domain["domain"]
    ENT["Entities · evaluation · roles · names · scopes · EN/DE messages"]
  end
  subgraph Persistence["persistence (driven adapters)"]
    DOCREPO["DocumentRepository&lt;E,Id&gt;<br/>FlagRepository.findByName · LogEntryRepository.findSince"]
    STORE[("Memory · JSON file · SQLite · MongoDB")]
  end
  subgraph Infrastructure["infrastructure"]
    SEC["SecuritySetup · Hs256TokenIssuer · Pbkdf2PasswordHasher"]
    CNT[MemoryEvaluationCounter]
    CFG[FflConfig loader]
    LOG[LoggingAuditTrail]
    WRK[HousekeepingWorker]
    CONT[FflContainer composition root]
  end
  ODATA & REST & CLI & GUI --> UC & SVCP
  AUTH --> UC
  UC -.implemented by.-> IA
  SVCP -.implemented by.-> SVC
  IA & SVC --> ENT
  IA & SVC --> REPO & GW & MSG & UOW
  REPO -.implemented by.-> DOCREPO --> STORE
  GW -.implemented by.-> SEC & CNT
  MSG -.implemented by.-> LOG
  WRK --> UC
  CONT --> IA & SVC & DOCREPO & SEC & CNT & LOG
```

REST management calls, the CLI and the GUI go through the same `FflODataEngine` as OData. Validation, authorization,
computed values and error messages are therefore the same on every channel. The evaluation API calls
`IEvaluateFlags` directly.

## 3. Life cycle of a flag

```mermaid
stateDiagram-v2
  [*] --> disabled : create (Configure) · copy (Configure)
  disabled --> enabled : enable (Toggle)
  enabled --> disabled : disable (Toggle)
  disabled --> archived : archive (Toggle)
  enabled --> archived : archive (Toggle)
  archived --> disabled : restore (Toggle)
  disabled --> [*] : delete (Configure, with its rules)
  enabled --> [*] : delete
  archived --> [*] : delete
  note right of enabled
    serves the first matching enabled rule,
    otherwise the default variation
  end note
  note right of archived
    serves the off variation;
    cannot be changed
  end note
```

A temporary flag (with `expiresAt`) is *expired* once that time has passed. This does not change its state; it
appears in the key figures and as a notification until it is archived.

## 4. Evaluation of a flag

```mermaid
flowchart TD
  A["evaluate(instance, flagName, identifier, attributes)"] --> B{flag found?}
  B -- no --> NF["notFound · no variation"]
  B -- yes --> C{state}
  C -- archived --> AR["off variation · archived"]
  C -- disabled --> OFF["off variation · off"]
  C -- enabled --> D["rules by priority, then creation (orderedRules)"]
  D --> E{next enabled rule?}
  E -- none left --> DEF["default variation · default"]
  E -- yes --> F{rule type}
  F -- identifiers --> G{identifier listed?}
  F -- percentage --> H{"identifier set and<br/>crc32(flagName ':' identifier) % 100 &lt; percentage?"}
  F -- attribute --> I{"compareAttribute(attributes[name], operator, values)<br/>case-insensitive; numbers for &gt; and &lt;"}
  G & H & I -- no --> E
  G & H & I -- yes --> R["rule variation · rule (id, name)"]
```

## 5. Sequence: a request of the evaluation API

```mermaid
sequenceDiagram
  participant App as Application / SDK
  participant API as FflApiController
  participant UC as EvaluateFlagsUseCase
  participant FR as IFlagRepository
  participant RR as IRuleRepository
  participant EV as domain evaluation
  participant C as IEvaluationCounter
  App->>API: POST /api/v1/feature-flags/evaluate/web-shop-prod<br/>{identifier: "ada", attributes: {plan: "gold"}}
  API->>API: contextOf(body) · validate attribute names
  API->>UC: evaluateAll(tenant, instance, flags, context, caller)
  UC->>UC: require scope Evaluate · at most maxEvaluationBatch named flags
  UC->>FR: flags of the instance
  UC->>RR: rules of the instance
  loop every flag
    UC->>EV: evaluateFlag(flag, rules of the flag, context)
    EV-->>UC: variation, reason, rule
    UC->>C: record(tenant, flagId, ruleId, now)
  end
  UC-->>API: EvaluationResult[]
  API-->>App: {results: [{flagName, variation, value (typed), reason, ruleName}], values: {flag: value}}
```

The OData action `EvaluateFlag` (quick test on the flag page) and the CLI command `evaluate` use the same use case.

## 6. Counting evaluations

```mermaid
sequenceDiagram
  participant UC as EvaluateFlagsUseCase
  participant C as MemoryEvaluationCounter
  participant Q as ManageFlagsUseCase / statistics
  participant W as HousekeepingWorker
  participant H as HousekeepingUseCase
  participant R as Repositories
  UC->>C: record(tenant, flag, rule, time)
  Q->>R: read flags and rules
  Q->>C: pending(tenant, flag)
  Q-->>Q: withPending: evaluationCount + pending, lastEvaluatedAt = max(…)
  W->>C: tenants() (plus workerTenants)
  W->>H: run(tenant)
  H->>C: drain(tenant)
  H->>R: add to evaluationCount / lastEvaluatedAt of flags and matchedCount / lastMatchedAt of rules
  Note over C,R: FflContainer.flushEvaluations() does the same when the server or a CLI command ends
```

## 7. Authorization of a call

```mermaid
flowchart TD
  A[HTTP request] --> B{authentication mode}
  B -- open --> T[Caller.system: every scope]
  B -- jwt / xsuaa --> C{valid bearer token?}
  C -- no --> R401[401]
  C -- yes --> D[RequestContext: tenant zid, user, scopes]
  D --> E{entity set / action scope<br/>FflODataEngine}
  E -- missing --> R403[403 Missing scope]
  E -- ok --> F[use case with the caller's scopes]
  T --> F
  F --> G{"use case scope check<br/>Read · Evaluate · Toggle (⊇ Evaluate) · Configure (⊇ Toggle) · Admin"}
  G -- missing --> R403b[403]
  G -- ok --> H["business rules: unique names, fixed members, archived flags,<br/>variations per type, variations in use, cascades"]
  H -- violated --> R422[409 conflict / 422 rule violation]
  H -- ok --> OK[200 / 201 / 204 + audit entry]
```

## 8. Sequence: login with the built-in JWT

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
    A-->>UI: 401 (localized message)
  else ok
    UC->>UC: scopes = union(roles.scopes)
    UC->>I: issue(tenant, user, scopes)
    UC->>L: login.succeeded
    A-->>UI: {access_token, expires_in, scope, user}
    UI->>UI: reload in the profile language if it differs
    UI->>UI: ODataModel with Authorization: Bearer …
  end
```

## 9. Header of the Fiori app

```mermaid
sequenceDiagram
  actor U as User
  participant SB as ShellBar (App controller)
  participant API as /api/v1/feature-flags
  participant N as NotificationService
  participant S as SearchService
  participant LS as localStorage
  SB->>API: GET /notifications (on start, every pollSeconds)
  API->>N: list(tenant, caller, language)
  N-->>API: expired / expiring / unused flags, changes of others, (Admin) locked users, failed logins
  API-->>SB: [{id, kind, priority, title, description, targetType, targetId, parentId}]
  SB->>LS: read ids of tenant/user → unread badge
  U->>SB: types "check" in the search
  SB->>API: GET /search?q=check&top=8 (debounced)
  API->>S: search(tenant, term, top, caller)
  S-->>SB: scored hits (instance, flag, rule, and for Admin user, role) → suggestions
  U->>SB: picks a hit / a notification
  SB->>SB: openTarget(type, id, parentId): flag page, flags of an instance, administration
  U->>SB: user menu → language DE
  SB->>API: PATCH /auth/me {language: "de"}
  SB->>LS: uim.featureflags.language = de → reload
  U->>SB: user menu → settings (theme, density, start page, polling)
  SB->>LS: uim.featureflags.settings (applied before UI5 starts)
```

## 10. Housekeeping

```mermaid
sequenceDiagram
  participant W as HousekeepingWorker (every housekeepingIntervalSeconds)
  participant H as HousekeepingUseCase
  participant C as IEvaluationCounter
  participant R as Repositories
  W->>H: run(tenant, system)
  activate H
  H->>C: drain(tenant)
  H->>R: write the evaluation counts to flags and rules
  H->>R: count temporary flags past their expiry (reported, not changed)
  H->>R: remove audit log entries older than logRetentionDays
  deactivate H
  H-->>W: HousekeepingResult {flushedFlags, flushedEvaluations, expiredFlags, logEntries} → metrics (/health)
```

## 11. Language of a request

```mermaid
sequenceDiagram
  participant B as Browser (sap-language / Accept-Language: de)
  participant M as withLanguage middleware
  participant E as FflODataEngine / use cases
  participant C as Message catalog (EN/DE)
  B->>M: request
  M->>M: normalizeLanguage → task-local "de"
  M->>E: handler
  E->>E: FeatureFlagsException(key, args)
  E->>C: renderMessage("de", key, args)
  C-->>E: localized message (also notifications and change texts)
  E-->>B: error + Content-Language: de
```

## 12. Deployment

```mermaid
flowchart LR
  subgraph BTP["SAP BTP Cloud Foundry (mta.yaml)"]
    AR[feature-flags-approuter<br/>Fiori app]
    SRV[feature-flags-srv<br/>uim-feature-flags-platform-service]
    XS[(XSUAA)]
    MDB[(MongoDB)]
    CFGS[(feature-flags-config<br/>user-provided)]
    AR -- forwardAuthToken --> SRV
    AR --- XS
    SRV --- XS
    SRV --- MDB
    SRV --- CFGS
  end
  subgraph K8S["Kubernetes (k8s/)"]
    POD[Deployment feature-flags<br/>container :8134]
    CM[(ConfigMap<br/>FEATURE_FLAGS_*)] --- POD
    SEC[(Secret: JWT secret,<br/>admin password, Mongo URI)] --- POD
  end
  USER((Browser)) --> AR
  APP((Application / SDK)) -- "client credentials<br/>scope Evaluate" --> SRV
```
