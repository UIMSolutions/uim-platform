# UML — UIM Redis Service

These diagrams use Mermaid. They cover:

* the domain model and the hexagonal components;
* the life cycles of plans, instances, backups and bindings;
* sequences for provisioning an instance, a write with eviction, the credentials of a binding and an access check;
* authorization, the login, housekeeping and the language of a request;
* the deployment.

See [README.md](README.md) for the concepts and [nafv4.md](nafv4.md) for the architecture description.

## 1. Domain model

```mermaid
classDiagram
  direction LR
  class ServicePlan {
    PlanId id
    TenantId tenantId
    string name
    string code
    PlanTier tier
    PlanStatus status
    string[] hyperscalers
    long memoryMb
    long maxConnections
    long maxBindings
    bool haSupported
    bool persistenceSupported
    long backupRetentionDays
    isAvailable() bool
    offers(Hyperscaler) bool
  }
  class ServiceInstance {
    InstanceId id
    string name
    PlanId planId
    Hyperscaler hyperscaler
    string region
    RedisVersion redisVersion
    InstanceStatus status
    string statusMessage
    long memoryMb
    long maxConnections
    bool haEnabled, tlsEnabled
    PersistenceMode persistenceMode
    MaxMemoryPolicy maxMemoryPolicy
    long timeoutSeconds
    bool notifyKeyspaceEvents
    bool backupEnabled
    long backupIntervalHours, backupRetentionDays
    string host
    long provisionedAt, lastBackupAt
    long hits, misses, evictedKeys, expiredKeys
    isRunning() bool
    isChangeable() bool
    isPending() bool
    moveTo(status, now, message)
    requireWithin(ServicePlan)
  }
  class ServiceBinding {
    BindingId id
    InstanceId instanceId
    string name
    string appName
    BindingStatus status
    string username
    string password
    long expiresAt, rotatedAt, revokedAt
    isUsableAt(now) bool
  }
  class AccessRule {
    AccessRuleId id
    InstanceId instanceId
    string cidr
    AccessAction action
    long priority
    RuleStatus status
    isActive() bool
  }
  class CacheEntry {
    CacheEntryId id
    InstanceId instanceId
    string key
    CacheEntryType entryType
    string value
    long ttlSeconds, expiresAt
    long hits, lastAccessedAt
    sizeBytes() long
    isVolatile() bool
    isExpiredAt(now) bool
  }
  class Backup {
    BackupId id
    InstanceId instanceId
    BackupKind kind
    BackupStatus status
    string message
    string snapshot
    long sizeBytes, keyCount
    long completedAt, expiresAt, restoredAt
    isOpen() bool
    isExpiredAt(now) bool
  }
  class UserAccount {
    UserAccountId id
    string displayName
    string email
    string language
    string passwordHash
    string[] roles
    bool locked
    long lockedUntil
  }
  class Role {
    RoleId id
    string name
    string[] scopes
    bool builtIn
    grants(scope) bool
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
  ServicePlan "1" <-- "*" ServiceInstance : planId
  ServiceInstance "1" <-- "*" ServiceBinding : instanceId
  ServiceInstance "1" <-- "*" AccessRule : instanceId
  ServiceInstance "1" <-- "*" CacheEntry : instanceId
  ServiceInstance "1" <-- "*" Backup : instanceId
  UserAccount "*" --> "*" Role : roles
```

Every entity mixes in `TenantEntity` (tenant id, created and updated at / by). Ids are typed (`PlanId`,
`InstanceId`, `BindingId`, …); `uim.service` already defines `ServiceInstanceId` and `ServiceBindingId`, so the
shorter names avoid the clash.

### Domain services

| Module | Content |
|---|---|
| `domain/services/transitions.d` | `successors(status)` of instances and backups, `canTransition`, `requireTransition`, `isFinal`, `statusChangeScope` (deleting needs Provision), `completedStatus` (what the housekeeping finishes) |
| `domain/services/eviction.d` | `selectEvictions(entries, needed, limit, policy, writtenKey, instance)`: LRU, LFU, random and TTL policies over all keys or only volatile ones; `noeviction` refuses |
| `domain/services/access.d` | `decideAccess(rules, address)` → `AccessDecision {allowed, ruleId, reason}` (`open`, `rule`, `allowList`, `noMatch`) |
| `domain/services/roles.d` | Built-in roles (Viewer, Developer, PlatformOperator, RedisManager, Administrator), `effectiveScopes` |
| `domain/types/network.d` | `IpAddress` (IPv4-mapped IPv6), `CidrBlock.contains`, `parseIpAddress`, `parseCidr` (host bits zero), canonical text (RFC 5952) |
| `domain/types/names.d` | Codes, DNS labels, regions, cache keys (≤ 512 bytes), e-mail addresses |
| `domain/types/scopes.d` | Read, Operate, Provision, Configure, Admin with implications; `Caller` |
| `domain/entities/cache_entry.d` | `requireValueShape`: JSON objects for hashes, arrays for lists, sets (no duplicates) and streams, numeric scores for sorted sets |
| `domain/exceptions/messages.d` | English and German message catalog |

## 2. Hexagonal components

```mermaid
flowchart LR
  subgraph Presentation["presentation (driving adapters)"]
    ODATA[OData v4 controller<br/>RdsODataEngine + EDM model]
    REST[RdsApiController<br/>/api/v1/redis]
    AUTH[AuthController<br/>/auth]
    HEALTH[RdsHealthController<br/>/health]
    WEB[FrontendController<br/>/app]
    CLI[uim-redis-cli]
    GUI[GtkD entity browser]
  end
  subgraph Ports["ports"]
    UC[[IManagePlans · IManageInstances<br/>IManageBindings · IManageAccessRules<br/>IManageBackups · IManageCacheEntries<br/>IHousekeeping · IAuthenticate · IManageUsers · IManageRoles · IAuditLog]]
    REPO[[IRdsRepository&lt;E,Id&gt; · ILogEntryRepository]]
    GW[[IClock · IPasswordHasher · ITokenIssuer · ISecretGenerator]]
    MSG[[IAuditTrail]]
    UOW[[IRdsUnitOfWork]]
  end
  subgraph Application["application"]
    IA[ResourceInteractor · Manage*UseCase<br/>HousekeepingUseCase · AccessUseCase · AuditLogUseCase]
    SVC[RdsStatisticsService · Capabilities · Demo data]
  end
  subgraph Domain["domain"]
    ENT[Entities · transitions · eviction · access · network · roles · names · scopes · EN/DE messages]
  end
  subgraph Persistence["persistence (driven adapters)"]
    DOCREPO[DocumentRepository&lt;E,Id&gt;<br/>entity ↔ record mapping]
    STORE[(Memory · JSON file · SQLite · MongoDB)]
  end
  subgraph Infrastructure["infrastructure"]
    SEC[SecuritySetup · Hs256TokenIssuer · Pbkdf2PasswordHasher · RandomSecretGenerator]
    CFG[RdsConfig loader]
    I18N[withLanguage · localizedMessage]
    LOG[LoggingAuditTrail]
    WRK[HousekeepingWorker]
    CONT[RdsContainer composition root]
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

REST, CLI and GUI all call the same `RdsODataEngine`. Validation, authorization, derived facts and error messages
are therefore identical on every channel. The derived facts are plan and instance names, counts, memory usage, hit
rate, remaining TTL and binding usability.

## 3. Life cycles

```mermaid
stateDiagram-v2
  direction LR
  state ServiceInstance {
    [*] --> provisioning
    provisioning --> active : housekeeping
    provisioning --> failed
    active --> updating : sizing / version / policy / features changed
    updating --> active : housekeeping
    updating --> failed
    active --> stopped
    stopped --> active
    failed --> provisioning : retry
    active --> deleting : Provision
    stopped --> deleting : Provision
    failed --> deleting : Provision
    deleting --> deleted : housekeeping
    deleted --> [*] : removed after deletedRetentionDays
  }
```

```mermaid
stateDiagram-v2
  direction LR
  state ServicePlan {
    [*] --> available
    available --> deprecated
    deprecated --> available
  }
  state Backup {
    [*] --> requested
    requested --> running
    requested --> failed
    running --> completed : snapshot of the keys
    running --> failed
    requested --> completed : housekeeping takes it
    completed --> [*] : removed after expiresAt
  }
  state ServiceBinding {
    [*] --> active
    active --> active : RotateBindingCredentials
    active --> revoked : RevokeBinding
    active --> expired_ : expiresAt passed (computed, not usable)
  }
```

## 4. Sequence: provisioning an instance

```mermaid
sequenceDiagram
  actor P as Platform operator
  participant UI as Fiori app (Instances page)
  participant E as RdsODataEngine
  participant UC as ManageInstancesUseCase
  participant D as ServiceInstance / ServicePlan
  participant R as Repositories (unit of work)
  participant W as HousekeepingWorker
  participant L as LoggingAuditTrail
  P->>UI: Create instance "orders-cache", plan STD-1G, AWS eu10
  UI->>E: POST ServiceInstances {name, planId, hyperscaler, region}
  E->>E: enforce scope Provision
  E->>UC: create(CreateCommand)
  UC->>R: plan, unique name
  UC->>D: requireWithin(plan), requireDnsLabel, instanceHost
  D-->>UC: host orders-cache.eu10.redis.aws.example, status provisioning
  UC->>R: save
  UC->>L: instance.created
  E-->>UI: 201 (status Provisioning)
  W->>UC: run housekeeping (timer)
  UC->>D: moveTo(active, now, "Ready")
  UC->>L: instance.active
```

## 5. Sequence: a write that evicts

```mermaid
sequenceDiagram
  actor Dv as Developer
  participant E as RdsODataEngine
  participant UC as ManageCacheEntriesUseCase
  participant EV as eviction.d
  participant R as Repositories (unit of work)
  participant L as LoggingAuditTrail
  Dv->>E: POST CacheEntries {instanceId, key, entryType, value, ttlSeconds}
  E->>E: enforce scope Operate
  E->>UC: create
  UC->>UC: running instance? requireValueShape(type, value)
  UC->>R: other keys of the instance (expired ones are dropped)
  UC->>EV: selectEvictions(others, sizeBytes, memoryBytes, policy, key)
  alt noeviction and full
    EV-->>UC: refuse
    UC-->>E: 422 rule.outOfMemory
  else policy allows
    EV-->>UC: keys to evict (e.g. least recently used)
    UC->>R: batch: remove evicted, save key, instance.evictedKeys += n
    UC->>L: cacheEntry.evicted (warning, keys)
    E-->>Dv: 201
  end
```

## 6. Sequence: credentials and access check

```mermaid
sequenceDiagram
  actor Dv as Developer
  participant UI as Fiori app (Connectivity page)
  participant E as RdsODataEngine
  participant B as ManageBindingsUseCase
  participant G as RandomSecretGenerator
  participant A as ManageAccessRulesUseCase
  participant AC as access.d
  Dv->>UI: Create binding "orders-app"
  UI->>E: POST ServiceBindings
  E->>B: create (scope Operate, running instance, maxBindings of the plan)
  B->>G: secret() — 32 random bytes, base64url
  B-->>UI: 201 (the row has no password)
  Dv->>UI: Credentials
  UI->>E: ShowBindingCredentials {id}
  E->>B: credentials (usable? audit binding.credentialsRead)
  B-->>UI: {host, port, username, password, tls, uri}
  Dv->>UI: Check access 10.66.1.2
  UI->>E: CheckAccess {instanceId, address}
  E->>A: check (scope Read)
  A->>AC: decideAccess(active rules by priority, address)
  AC-->>UI: {allowed: false, ruleId: lab-network, reason: rule}
```

## 7. Authorization of a call

```mermaid
flowchart TD
  A[HTTP request] --> B{authentication mode}
  B -- open --> T[Caller.system: every scope]
  B -- jwt / xsuaa --> C{valid bearer token?}
  C -- no --> R401[401]
  C -- yes --> D[RequestContext: tenant zid, user, scopes]
  D --> E{entity set / action scope<br/>RdsODataEngine.enforceScopes}
  E -- missing --> R403[403 Missing scope]
  E -- ok --> F[use case with the caller's scopes]
  T --> F
  F --> G{"use case scope check<br/>Read · Operate · Provision (⊇ Operate) · Configure (⊇ Provision) · Admin<br/>deleting an instance needs Provision"}
  G -- missing --> R403b[403]
  G -- ok --> H[business rules: status network, plan limits, running instance, value shape, memory]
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

## 9. Housekeeping

```mermaid
sequenceDiagram
  participant W as HousekeepingWorker (timer)
  participant H as HousekeepingUseCase
  participant R as Repositories
  W->>H: run(tenant, system)
  activate H
  H->>R: finish pending operations (provisioning / updating → active, deleting → deleted)
  H->>R: take requested backups and scheduled backups that are due (snapshot of the keys)
  H->>R: remove expired keys (instance.expiredKeys += n) and expired backups
  H->>R: remove instances deleted before deletedRetentionDays, with keys, bindings, rules and backups
  H->>R: remove audit log entries older than logRetentionDays
  deactivate H
  H-->>W: HousekeepingResult {completedOperations, backupsTaken, expiredKeys, expiredBackups, removedInstances, removedBindings, logEntries} → metrics (/health)
```

## 10. Language of a request

```mermaid
sequenceDiagram
  participant B as Browser (sap-language / Accept-Language: de)
  participant M as withLanguage middleware
  participant E as RdsODataEngine
  participant C as Message catalog (EN/DE)
  B->>M: request
  M->>M: normalizeLanguage → task-local "de"
  M->>E: handler
  E->>E: RedisException(key, args)
  E->>C: renderMessage("de", key, args)
  C-->>E: "Service-Instanz 'analytics' ist stopped und läuft nicht"
  E-->>B: error + Content-Language: de
```

## 11. Deployment

```mermaid
flowchart LR
  subgraph BTP["SAP BTP Cloud Foundry (mta.yaml)"]
    AR[redis-approuter<br/>Fiori app]
    SRV[redis-srv<br/>uim-redis-platform-service]
    XS[(XSUAA)]
    MDB[(MongoDB)]
    CFGS[(redis-config<br/>user-provided)]
    AR -- forwardAuthToken --> SRV
    AR --- XS
    SRV --- XS
    SRV --- MDB
    SRV --- CFGS
  end
  subgraph K8S["Kubernetes (k8s/)"]
    POD[Deployment redis<br/>container :8130]
    CM[(ConfigMap<br/>REDIS_*)] --- POD
    SEC[(Secret: JWT secret,<br/>admin password, Mongo URI)] --- POD
  end
  USER((Browser)) --> AR
  USER --> POD
  APP((Applications / CI)) -- "POST /bindings/{id}/credentials<br/>(scope Operate)" --> AR
```
