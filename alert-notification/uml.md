# UML — UIM Alert Notification Service

These diagrams use Mermaid. They cover:

* the domain model and the hexagonal components;
* the life cycles of deliveries, events, subscriptions and actions;
* sequences for sending an event, a retry with fallback, the preview, and a test;
* the matching rules, authorization, the login, housekeeping and the language of a request;
* the deployment.

See [README.md](README.md) for the concepts and [nafv4.md](nafv4.md) for the architecture description.

## 1. Domain model

```mermaid
classDiagram
  direction LR
  class Condition {
    ConditionId id
    TenantId tenantId
    string name
    string description
    PropertyKey propertyKey
    string tagKey
    Predicate predicate
    string propertyValue
    bool mandatory
    string[] labels
    groupKey() string
    validate()
  }
  class Action {
    ActionId id
    string name
    ActionType type_
    ResourceState state
    string destination
    string fallbackActionId
    string[] labels
    long deliveredCount, failedCount
    long lastDeliveredAt, lastFailedAt
    isEnabled() bool
    validate()
  }
  class Subscription {
    SubscriptionId id
    string name
    string[] conditionIds
    string[] actionIds
    ResourceState state
    long snoozedUntil
    string[] labels
    long matchedCount, lastMatchedAt
    isEnabled() bool
    isSnoozedAt(now) bool
    isActiveAt(now) bool
  }
  class AlertEvent {
    AlertEventId id
    string eventType
    EventCategory category
    EventSeverity severity
    string subject, body
    string region
    string resourceName, resourceType, resourceInstance
    string[] tags
    long eventTimestamp
    string[] subscriptionIds
    EventStatus status
    long deliveryCount, deliveredCount, pendingCount, failedCount
  }
  class Delivery {
    DeliveryId id
    AlertEventId eventId
    SubscriptionId subscriptionId
    ActionId actionId
    ActionType actionType
    DeliveryStatus status
    int attempts
    long lastAttemptAt, nextAttemptAt, deliveredAt
    string message
    bool viaFallback
    bool test
    isDue(now) bool
    isStored() bool
    recordAttempt(success, outcome, now, maxAttempts, baseDelay)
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
  Subscription "*" --> "1..*" Condition : conditionIds
  Subscription "*" --> "1..*" Action : actionIds
  Action "*" --> "0..1" Action : fallbackActionId
  AlertEvent "1" <-- "*" Delivery : eventId
  Action "1" <-- "*" Delivery : actionId
  Subscription "0..1" <-- "*" Delivery : subscriptionId
  UserAccount "*" --> "*" Role : roles
```

Every entity mixes in `TenantEntity`, which holds the tenant id and the created and updated time and user. Ids are
typed (`ConditionId`, `ActionId`, `SubscriptionId`, `AlertEventId`, `DeliveryId`, …). The routing figures of an
event (`status`, delivery counts) are kept in step with its deliveries by `summarizeDeliveries`.

### Domain services

| Module | Content |
|---|---|
| `domain/services/matching.d` | `propertyOf(event, key, tagKey)`, `conditionMatches(condition, event)` (case-insensitive texts, numeric and severity-rank comparisons), `subscriptionMatches(subscription, conditions, event, now)` (active; mandatory; property groups or-within, and-across) |
| `domain/services/routing.d` | `summarizeDeliveries(event, deliveries)`, `eventStatusOf(total, delivered, pending, failed)`, `fallbackFor(delivery, actions)` (enabled, one level, never for tests or fallbacks) |
| `domain/services/transitions.d` | The delivery status network: pending → delivered \| failed, failed → pending (retry) |
| `domain/services/roles.d` | Built-in roles (Viewer, EventProducer, AlertOperator, AlertManager, Administrator), `effectiveScopes` |
| `domain/types/names.d` | Event types, regions, tags (`normalizeTags`: sorted, unique keys, at most 20), e-mail addresses and lists, URL hosts |
| `domain/types/scopes.d` | Read, Produce, Operate, Configure, Admin with implications; `Caller` |
| `domain/enumerations/alert.d` | Categories, severities with `severityRank`, event and delivery statuses, property keys, predicates, action types (`usesUrl`), states, log categories |
| `domain/exceptions/messages.d` | English and German message catalog |

## 2. Hexagonal components

```mermaid
flowchart LR
  subgraph Presentation["presentation (driving adapters)"]
    ODATA[OData v4 controller<br/>AnsODataEngine + EDM model]
    REST[AnsApiController<br/>/api/v1/alert-notification<br/>SAP payload normalizer]
    AUTH[AuthController<br/>/auth]
    HEALTH[AnsHealthController<br/>/health]
    WEB[FrontendController<br/>/app]
    CLI[uim-alert-notification-cli]
    GUI[GtkD entity browser]
  end
  subgraph Ports["ports"]
    UC[["IManageConditions · IManageActions · IManageSubscriptions<br/>IManageEvents · IManageDeliveries · IHousekeeping<br/>IAuthenticate · IManageUsers · IManageRoles · IAuditLog"]]
    REPO[["IAnsRepository&lt;E,Id&gt; · IAlertEventRepository<br/>IDeliveryRepository · ILogEntryRepository"]]
    GW[["IClock · IPasswordHasher · ITokenIssuer · IDeliveryChannel"]]
    MSG[[IAuditTrail]]
    UOW[[IAnsUnitOfWork]]
  end
  subgraph Application["application"]
    IA["ResourceInteractor · Manage*UseCase<br/>HousekeepingUseCase · AccessUseCase · AuditLogUseCase"]
    DSP["DeliveryDispatcher<br/>preview · route · attempt · reattempt · fallback · sendTest"]
    SVC["AnsStatisticsService · Capabilities · Demo data"]
  end
  subgraph Domain["domain"]
    ENT["Entities · matching · routing · transitions · roles · names · scopes · EN/DE messages"]
  end
  subgraph Persistence["persistence (driven adapters)"]
    DOCREPO["DocumentRepository&lt;E,Id&gt;<br/>AlertEventRepository · DeliveryRepository.findDue"]
    STORE[("Memory · JSON file · SQLite · MongoDB")]
  end
  subgraph Infrastructure["infrastructure"]
    SEC["SecuritySetup · Hs256TokenIssuer · Pbkdf2PasswordHasher"]
    CH[SimulatedDeliveryChannel<br/>.invalid hosts fail]
    CFG[AnsConfig loader]
    I18N["withLanguage · localizedMessage"]
    LOG[LoggingAuditTrail]
    WRK[HousekeepingWorker]
    CONT[AnsContainer composition root]
  end
  ODATA & REST & CLI & GUI --> UC
  AUTH --> UC
  UC -.implemented by.-> IA
  IA --> DSP
  IA & DSP --> ENT
  IA & DSP --> REPO & GW & MSG & UOW
  REPO -.implemented by.-> DOCREPO --> STORE
  GW -.implemented by.-> SEC & CH
  MSG -.implemented by.-> LOG
  WRK --> UC
  CONT --> IA & DSP & DOCREPO & SEC & CH & LOG
```

REST, CLI and GUI all call the same `AnsODataEngine`, so validation, authorization, computed values and error
messages are identical on every channel. The computed values include condition expressions, names of referenced
objects, use counts, subscription activity and event status. A real mail or HTTP client replaces
`SimulatedDeliveryChannel` in the container constructor, which takes an optional `IDeliveryChannel`.

## 3. Life cycles

```mermaid
stateDiagram-v2
  direction LR
  state Delivery {
    [*] --> pending : routed (attempted at once)
    pending --> delivered : attempt succeeds
    pending --> pending : attempt fails, attempts < max<br/>nextAttemptAt = now + base·2^(n-1)
    pending --> failed : last attempt fails<br/>(fallback delivery created)
    failed --> pending : RetryDelivery (Operate)
    delivered --> [*]
  }
```

```mermaid
stateDiagram-v2
  direction LR
  state AlertEvent {
    [*] --> unmatched : no subscription matches
    [*] --> pending : a delivery is pending
    [*] --> delivered : every delivery delivered
    pending --> delivered
    pending --> partial : some failed, some delivered
    pending --> undelivered : every delivery failed
    partial --> pending : retry
    undelivered --> pending : retry
  }
  state Subscription {
    [*] --> enabled
    enabled --> disabled : SetSubscriptionState
    disabled --> enabled
    enabled --> snoozed : SnoozeSubscription(minutes)
    snoozed --> enabled : time up (housekeeping) or minutes 0
  }
  state Action {
    [*] --> enabled_
    enabled_ --> disabled_ : SetActionState
    disabled_ --> enabled_
  }
```

The event status is not stored independently. It is computed by `eventStatusOf` from the deliveries of the event,
whenever a delivery changes.

## 4. Sequence: sending an event

```mermaid
sequenceDiagram
  actor P as Producer (scope Produce)
  participant API as AnsApiController / AnsODataEngine
  participant UC as ManageEventsUseCase
  participant D as DeliveryDispatcher
  participant M as matching.d
  participant CH as IDeliveryChannel
  participant R as Repositories (unit of work)
  participant L as LoggingAuditTrail
  P->>API: POST /events {eventType, severity, subject, affectedResource, tags {env: prod}}
  API->>API: normalizeEventPayload (SAP format → EventInput)
  API->>UC: create(CreateCommand)
  UC->>UC: requireEventType, normalizeTags, time ≤ now + 1 h
  UC->>R: save event
  UC->>D: route(event) (afterCreate)
  D->>R: subscriptions, conditions, actions of the tenant
  D->>M: subscriptionMatches(s, conditions, event, now) for each
  M-->>D: matching subscriptions
  loop each enabled action of them (once per action)
    D->>CH: send(action, event)
    CH-->>D: DeliveryOutcome {success, message}
    D->>D: delivery.recordAttempt(…)
    D->>R: save delivery, action counters
  end
  D->>D: summarizeDeliveries(event)
  D->>R: save event, subscription.matchedCount
  D->>L: event.received · delivery.failed (if any)
  API-->>P: 201 {id, status, deliveryCount, deliveredCount, pendingCount, failedCount}
```

## 5. Sequence: retry and fallback

```mermaid
sequenceDiagram
  participant W as HousekeepingWorker (timer)
  participant H as HousekeepingUseCase
  participant D as DeliveryDispatcher
  participant RT as routing.d
  participant CH as IDeliveryChannel
  participant R as Repositories
  participant L as LoggingAuditTrail
  W->>H: run(tenant, system)
  H->>R: deliveries.findDue(now) — pending, nextAttemptAt ≤ now
  loop each due delivery
    H->>D: reattempt(delivery)
    D->>CH: send(action, event)
    alt success
      D->>R: delivery delivered (recovered)
    else failure and attempts < maxDeliveryAttempts
      D->>R: nextAttemptAt = now + retryDelaySeconds · 2^(attempts-1) (≤ 1 day)
    else last attempt failed
      D->>R: delivery failed, action.failedCount++
      D->>L: delivery.failed (warning)
      D->>RT: fallbackFor(delivery, actions)
      opt enabled fallback action, not a fallback or test itself
        D->>CH: send(fallback, event)
        D->>R: new delivery {viaFallback: true}
        D->>L: delivery.fallback
      end
    end
    D->>R: refreshEvent (summarizeDeliveries)
  end
  H-->>W: HousekeepingResult {retriedDeliveries, recoveredDeliveries, failedDeliveries, fallbackDeliveries, …}
```

## 6. Sequence: preview and test

```mermaid
sequenceDiagram
  actor M as Alert manager
  participant UI as Fiori app (Send Event dialog / Routing page)
  participant E as AnsODataEngine
  participant UC as ManageEventsUseCase / ManageActionsUseCase
  participant D as DeliveryDispatcher
  participant CH as IDeliveryChannel
  M->>UI: Preview Routing (sample event)
  UI->>E: PreviewRouting {eventType, severity, region, tags[]} (scope Read)
  E->>UC: preview(CreateCommand)
  UC->>D: preview(event) — matching only, nothing saved or sent
  D-->>UI: RoutingPreview {subscriptionsText, actionsText}
  M->>UI: Send Test (action "ops-slack")
  UI->>E: TestAction {id} (scope Operate)
  E->>UC: sendTest(id)
  UC->>UC: action enabled? (rule.actionDisabled)
  UC->>D: sendTest(action, probe event)
  D->>CH: send(action, probe)
  D-->>UI: Delivery {status, message, test: true} — one attempt, no KPIs
```

## 7. Matching of a subscription

```mermaid
flowchart TD
  S[subscription + event] --> A{enabled and not snoozed?}
  A -- no --> N[no match]
  A -- yes --> B{every mandatory condition matches?}
  B -- no --> N
  B -- yes --> C[group the other conditions by property<br/>tags by tag key]
  C --> D{in every group:<br/>at least one condition matches?}
  D -- no --> N
  D -- yes --> Y["match → deliveries for the enabled actions"]
  subgraph Condition["conditionMatches"]
    P[value of the property / tag] --> Q{predicate}
    Q -- "equals · contains · startsWith · …" --> T[text, case-insensitive]
    Q -- "lessThan · greaterThan" --> U[numbers numerically,<br/>severities by rank, else lexically]
    Q -- "exists · notExists" --> V[property / tag present]
  end
```

## 8. Authorization of a call

```mermaid
flowchart TD
  A[HTTP request] --> B{authentication mode}
  B -- open --> T[Caller.system: every scope]
  B -- jwt / xsuaa --> C{valid bearer token?}
  C -- no --> R401[401]
  C -- yes --> D[RequestContext: tenant zid, user, scopes]
  D --> E{entity set / action scope<br/>AnsODataEngine.enforceScopes}
  E -- missing --> R403[403 Missing scope]
  E -- ok --> F[use case with the caller's scopes]
  T --> F
  F --> G{"use case scope check<br/>Read · Produce · Operate (⊇ Produce) · Configure (⊇ Operate) · Admin<br/>deleting events needs Configure"}
  G -- missing --> R403b[403]
  G -- ok --> H[business rules: unique names, references in use, fallback chain, snooze range, immutable events, retry only failed]
  H -- violated --> R422[409 conflict / 422 rule violation]
  H -- ok --> OK[200 / 201 / 204 + audit entry]
```

## 9. Sequence: login with the built-in JWT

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

## 10. Housekeeping

```mermaid
sequenceDiagram
  participant W as HousekeepingWorker (every housekeepingIntervalSeconds)
  participant H as HousekeepingUseCase
  participant R as Repositories
  W->>H: run(tenant, system)
  activate H
  H->>R: retry the due deliveries, with fallbacks (section 5)
  H->>R: end the snoozes whose time is up
  H->>R: remove events older than eventRetentionDays, with their deliveries
  H->>R: remove audit log entries older than logRetentionDays
  deactivate H
  H-->>W: HousekeepingResult {retriedDeliveries, recoveredDeliveries, failedDeliveries, fallbackDeliveries, endedSnoozes, expiredEvents, logEntries} → metrics (/health)
```

## 11. Language of a request

```mermaid
sequenceDiagram
  participant B as Browser (sap-language / Accept-Language: de)
  participant M as withLanguage middleware
  participant E as AnsODataEngine
  participant C as Message catalog (EN/DE)
  B->>M: request
  M->>M: normalizeLanguage → task-local "de"
  M->>E: handler
  E->>E: AlertNotificationException(key, args)
  E->>C: renderMessage("de", key, args)
  C-->>E: "Aktion 'Teams channel (developers)' ist ausgeschaltet"
  E-->>B: error + Content-Language: de
```

## 12. Deployment

```mermaid
flowchart LR
  subgraph BTP["SAP BTP Cloud Foundry (mta.yaml)"]
    AR[alert-notification-approuter<br/>Fiori app]
    SRV[alert-notification-srv<br/>uim-alert-notification-platform-service]
    XS[(XSUAA)]
    MDB[(MongoDB)]
    CFGS[(alert-notification-config<br/>user-provided)]
    AR -- forwardAuthToken --> SRV
    AR --- XS
    SRV --- XS
    SRV --- MDB
    SRV --- CFGS
  end
  subgraph K8S["Kubernetes (k8s/)"]
    POD[Deployment alert-notification<br/>container :8131]
    CM[(ConfigMap<br/>ALERT_NOTIFICATION_*)] --- POD
    SEC[(Secret: JWT secret,<br/>admin password, Mongo URI)] --- POD
  end
  USER((Browser)) --> AR
  USER --> POD
  PROD((Producers / CI)) -- "POST /events<br/>(client credentials, scope Produce)" --> SRV
  CONS((Consumers)) -- "GET /matched-events<br/>(scope Read)" --> SRV
  SRV -. IDeliveryChannel .-> EXT(("Mail · Slack · Teams · webhooks<br/>ServiceNow · PagerDuty · Jira"))
```
